//! Which saved login may be offered for an app or a site.
//!
//! An app matches only when both the package name and the signing
//! certificate match the values stored the first time it was linked.
//! A site matches only the registrable domain (eTLD+1). A look-alike
//! host, or the same package with a new signer, is not offered.

use std::collections::HashSet;
use std::sync::OnceLock;

/// A login the user has linked to an Android app.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct SavedApp {
    pub(crate) id: String,
    pub(crate) package: String,
    pub(crate) cert_sha256: String,
}

/// A login the user has linked to a website, stored as its registrable domain.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct SavedWeb {
    pub(crate) id: String,
    pub(crate) registrable: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) enum AppMatch {
    None,
    /// Certificate no longer matches. Do not fill.
    SignerChanged {
        saved: String,
        seen: String,
        /// Logins linked to this package whose certificate did not match.
        ids: Vec<String>,
    },
    Offers(Vec<String>),
}

/// Registrable domain, or `None` when the host is not a name we can match
/// (empty, an IP address, or a public suffix with nothing to the left).
pub(crate) fn registrable_domain(host: &str) -> Option<String> {
    let host = normalize_host(host)?;
    if is_ip(&host) {
        return Some(host);
    }
    let labels: Vec<&str> = host.split('.').collect();
    if labels
        .iter()
        .any(|label| label.is_empty() || !label_ok(label))
    {
        return None;
    }
    let rules = suffix_rules();
    let mut best_labels = 0usize;
    let mut best_kind = RuleKind::Star;
    let mut best_at = labels.len();
    for start in 0..labels.len() {
        let tail = labels[start..].join(".");
        let count = labels.len() - start;
        if rules.exception.contains(&tail) && count >= best_labels {
            best_labels = count;
            best_kind = RuleKind::Exception;
            best_at = start;
        }
        if rules.normal.contains(&tail) && count > best_labels {
            best_labels = count;
            best_kind = RuleKind::Normal;
            best_at = start;
        }
        if start > 0 && rules.wildcard.contains(&tail) {
            let count = labels.len() - start + 1;
            if count > best_labels {
                best_labels = count;
                best_kind = RuleKind::Wildcard;
                best_at = start - 1;
            }
        }
    }
    let suffix_at = match best_kind {
        RuleKind::Star => labels.len().saturating_sub(1),
        RuleKind::Exception => best_at + 1,
        RuleKind::Normal | RuleKind::Wildcard => best_at,
    };
    if suffix_at == 0 {
        return None;
    }
    Some(labels[suffix_at - 1..].join("."))
}

pub(crate) fn match_web(host: &str, saved: &[SavedWeb]) -> Vec<String> {
    let Some(registrable) = registrable_domain(host) else {
        return Vec::new();
    };
    if is_ip(&registrable) {
        return saved
            .iter()
            .filter(|item| item.registrable == registrable)
            .map(|item| item.id.clone())
            .collect();
    }
    saved
        .iter()
        .filter(|item| item.registrable == registrable && !is_ip(&item.registrable))
        .map(|item| item.id.clone())
        .collect()
}

pub(crate) fn match_app(package: &str, cert_sha256: &str, saved: &[SavedApp]) -> AppMatch {
    let package = package.trim();
    if package.is_empty() || package.contains(' ') {
        return AppMatch::None;
    }
    let Some(seen) = normalize_cert(cert_sha256) else {
        return AppMatch::None;
    };
    let same: Vec<&SavedApp> = saved
        .iter()
        .filter(|item| item.package == package)
        .collect();
    if same.is_empty() {
        return AppMatch::None;
    }
    let offers: Vec<String> = same
        .iter()
        .filter(|item| normalize_cert(&item.cert_sha256).as_deref() == Some(seen.as_str()))
        .map(|item| item.id.clone())
        .collect();
    if !offers.is_empty() {
        return AppMatch::Offers(offers);
    }
    let saved_cert = normalize_cert(&same[0].cert_sha256).unwrap_or_default();
    let ids = same
        .iter()
        .filter(|item| normalize_cert(&item.cert_sha256).as_deref() != Some(seen.as_str()))
        .map(|item| item.id.clone())
        .collect();
    AppMatch::SignerChanged {
        saved: saved_cert,
        seen,
        ids,
    }
}

fn normalize_host(host: &str) -> Option<String> {
    let host = host.trim().trim_end_matches('.').to_ascii_lowercase();
    if host.is_empty() || host.len() > 253 || host.contains('/') || host.contains(' ') {
        return None;
    }
    if host.chars().any(|c| !c.is_ascii() || c.is_ascii_control()) {
        return None;
    }
    Some(host)
}

fn label_ok(label: &str) -> bool {
    if label.len() > 63 || label.starts_with('-') || label.ends_with('-') {
        return false;
    }
    label.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
}

fn is_ip(host: &str) -> bool {
    let parts: Vec<&str> = host.split('.').collect();
    parts.len() == 4 && parts.iter().all(|part| part.parse::<u8>().is_ok())
}

fn normalize_cert(value: &str) -> Option<String> {
    let hex: String = value
        .chars()
        .filter(|c| *c != ':' && !c.is_whitespace())
        .flat_map(|c| c.to_lowercase())
        .collect();
    if hex.len() != 64 || !hex.chars().all(|c| c.is_ascii_hexdigit()) {
        return None;
    }
    Some(hex)
}

#[derive(Clone, Copy)]
enum RuleKind {
    Star,
    Normal,
    Wildcard,
    Exception,
}

struct SuffixRules {
    normal: HashSet<String>,
    wildcard: HashSet<String>,
    exception: HashSet<String>,
}

fn suffix_rules() -> &'static SuffixRules {
    static RULES: OnceLock<SuffixRules> = OnceLock::new();
    RULES.get_or_init(|| {
        let mut rules = SuffixRules {
            normal: HashSet::new(),
            wildcard: HashSet::new(),
            exception: HashSet::new(),
        };
        for line in include_str!("public_suffix_list.dat").lines() {
            let line = line.trim();
            if line.is_empty() || line.starts_with("//") {
                continue;
            }
            if let Some(rest) = line.strip_prefix('!') {
                rules.exception.insert(rest.to_ascii_lowercase());
            } else if let Some(rest) = line.strip_prefix("*.") {
                rules.wildcard.insert(rest.to_ascii_lowercase());
            } else {
                rules.normal.insert(line.to_ascii_lowercase());
            }
        }
        rules
    })
}

/// What the autofill service may return before the vault is unlocked.
///
/// There is no field for a username or a password. The chip text is the
/// product name. Android must open the authentication activity before any
/// dataset is allowed to hold a secret. The Android service uses the same
/// rule: an empty placeholder and the product name, checked in
/// `AutofillPolicyTest`.
#[cfg(test)]
#[derive(Debug, PartialEq, Eq)]
pub(crate) struct UnauthenticatedFill {
    pub(crate) presentation: &'static str,
    pub(crate) requires_authentication: bool,
}

#[cfg(test)]
pub(crate) fn unauthenticated_fill() -> UnauthenticatedFill {
    UnauthenticatedFill {
        presentation: "Keyvault",
        requires_authentication: true,
    }
}

/// A saved login reduced to the fields the matcher needs.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct LinkedLogin {
    pub(crate) id: String,
    pub(crate) username: String,
    pub(crate) package: String,
    pub(crate) cert_sha256: String,
    pub(crate) url: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct SaveRequest {
    pub(crate) package: String,
    pub(crate) cert_sha256: String,
    pub(crate) host: String,
    pub(crate) username: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) enum SavePlan {
    Create,
    Update(String),
}

/// Web domain wins over the browser package. An empty host matches the app.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) enum FillDecision {
    None,
    Offers(Vec<String>),
    SignerChanged {
        saved: String,
        seen: String,
        ids: Vec<String>,
    },
}

pub(crate) fn decide_fill(
    package: &str,
    cert_sha256: &str,
    host: &str,
    apps: &[SavedApp],
    webs: &[SavedWeb],
) -> FillDecision {
    if !host.trim().is_empty() {
        let ids = match_web(host, webs);
        return if ids.is_empty() {
            FillDecision::None
        } else {
            FillDecision::Offers(ids)
        };
    }
    match match_app(package, cert_sha256, apps) {
        AppMatch::None => FillDecision::None,
        AppMatch::Offers(ids) => FillDecision::Offers(ids),
        AppMatch::SignerChanged { saved, seen, ids } => {
            FillDecision::SignerChanged { saved, seen, ids }
        }
    }
}

pub(crate) fn plan_save(request: &SaveRequest, saved: &[LinkedLogin]) -> SavePlan {
    let username = request.username.trim().to_ascii_lowercase();
    if username.is_empty() {
        return SavePlan::Create;
    }
    let host = request.host.trim();
    if !host.is_empty() {
        let Some(domain) = registrable_domain(host) else {
            return SavePlan::Create;
        };
        for item in saved {
            let Some(item_domain) = registrable_domain(&host_of(&item.url)) else {
                continue;
            };
            if item_domain == domain && same_username(&item.username, &username) {
                return SavePlan::Update(item.id.clone());
            }
        }
        return SavePlan::Create;
    }
    let Some(cert) = normalize_cert(&request.cert_sha256) else {
        return SavePlan::Create;
    };
    let package = request.package.trim();
    if package.is_empty() {
        return SavePlan::Create;
    }
    for item in saved {
        if item.package != package || !same_username(&item.username, &username) {
            continue;
        }
        if normalize_cert(&item.cert_sha256).as_deref() == Some(cert.as_str()) {
            return SavePlan::Update(item.id.clone());
        }
    }
    SavePlan::Create
}

pub(crate) fn signature_history_line(now_ms: i64) -> String {
    format!("{} Trusted a new signing certificate", utc_stamp(now_ms))
}

pub(crate) fn append_history(existing: &str, line: &str) -> String {
    let existing = existing.trim();
    if existing.is_empty() {
        line.to_string()
    } else {
        format!("{existing}\n{line}")
    }
}

fn same_username(stored: &str, requested_lower: &str) -> bool {
    stored.trim().eq_ignore_ascii_case(requested_lower)
}

/// Host from a URL or a bare host. Userinfo and the port are dropped.
pub(crate) fn host_of(url: &str) -> String {
    let trimmed = url.trim();
    let rest = trimmed
        .split_once("://")
        .map(|(_, rest)| rest)
        .unwrap_or(trimmed);
    let rest = rest.split(['/', '?', '#']).next().unwrap_or(rest);
    let rest = rest.rsplit_once('@').map(|(_, host)| host).unwrap_or(rest);
    if let Some(stripped) = rest.strip_prefix('[') {
        return stripped.split(']').next().unwrap_or("").to_string();
    }
    rest.split(':').next().unwrap_or(rest).to_string()
}

fn utc_stamp(now_ms: i64) -> String {
    let secs = now_ms.div_euclid(1000);
    let days = secs.div_euclid(86_400);
    let tod = secs.rem_euclid(86_400) as u32;
    let (year, month, day) = civil_from_days(days);
    format!(
        "{year:04}-{month:02}-{day:02} {:02}:{:02}:{:02} UTC",
        tod / 3600,
        (tod % 3600) / 60,
        tod % 60
    )
}

/// Howard Hinnant's `civil_from_days`. `days` is the Unix day count.
fn civil_from_days(days: i64) -> (i64, u32, u32) {
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = (z - era * 146_097) as u64;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365;
    let mut year = yoe as i64 + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = (doy - (153 * mp + 2) / 5 + 1) as u32;
    let month = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
    if month <= 2 {
        year += 1;
    }
    (year, month, day)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn web(id: &str, registrable: &str) -> SavedWeb {
        SavedWeb {
            id: id.to_string(),
            registrable: registrable.to_string(),
        }
    }

    fn app(id: &str, package: &str, cert: &str) -> SavedApp {
        SavedApp {
            id: id.to_string(),
            package: package.to_string(),
            cert_sha256: cert.to_string(),
        }
    }

    const CERT_A: &str = "21054eab1be2a2e09f85016e1f298709686a4854b244bb6a5a134ea14deec8b7";
    const CERT_B: &str = "00000000000000000000000000000000000000000000000000000000000000ab";

    #[test]
    fn registrable_domains_follow_the_public_suffix_list() {
        assert_eq!(
            registrable_domain("Example.COM").as_deref(),
            Some("example.com")
        );
        assert_eq!(
            registrable_domain("www.example.com").as_deref(),
            Some("example.com")
        );
        assert_eq!(
            registrable_domain("login.example.co.uk.").as_deref(),
            Some("example.co.uk")
        );
        assert_eq!(
            registrable_domain("foo.github.io").as_deref(),
            Some("foo.github.io")
        );
        assert_eq!(
            registrable_domain("bar.foo.github.io").as_deref(),
            Some("foo.github.io")
        );
        assert_eq!(registrable_domain("www.ck").as_deref(), Some("www.ck"));
        assert_eq!(
            registrable_domain("bar.foo.ck").as_deref(),
            Some("bar.foo.ck")
        );
        assert_eq!(registrable_domain("com"), None);
        assert_eq!(registrable_domain("github.io"), None);
    }

    #[test]
    fn web_match_ignores_lookalikes_and_other_sites() {
        let saved = [web("bank", "paypal.com"), web("io", "foo.github.io")];
        assert_eq!(
            match_web("login.paypal.com", &saved),
            vec!["bank".to_string()]
        );
        assert_eq!(
            match_web("WWW.PayPal.com", &saved),
            vec!["bank".to_string()]
        );
        assert!(match_web("paypa1.com", &saved).is_empty());
        assert!(match_web("paypal.com.evil.com", &saved).is_empty());
        assert!(match_web("notpaypal.com", &saved).is_empty());
        assert!(match_web("evil.github.io", &saved).is_empty());
        assert_eq!(match_web("a.foo.github.io", &saved), vec!["io".to_string()]);
        assert!(match_web("xn--pypal-4ve.com", &saved).is_empty());
        assert!(match_web("gооgle.com", &saved).is_empty());
    }

    #[test]
    fn ip_addresses_match_only_themselves() {
        let saved = [web("box", "10.1.2.3")];
        assert_eq!(match_web("10.1.2.3", &saved), vec!["box".to_string()]);
        assert!(match_web("10.9.2.3", &saved).is_empty());
        assert!(match_web("10.1.2.3.example.com", &saved).is_empty());
    }

    #[test]
    fn app_match_requires_the_same_package_and_signer() {
        let saved = [app("bank", "com.example.bank", CERT_A)];
        assert_eq!(
            match_app("com.example.bank", CERT_A, &saved),
            AppMatch::Offers(vec!["bank".to_string()])
        );
        assert_eq!(
            match_app("com.example.bank", &CERT_A.to_uppercase(), &saved),
            AppMatch::Offers(vec!["bank".to_string()])
        );
        let coloned = CERT_A
            .as_bytes()
            .chunks(2)
            .map(|pair| std::str::from_utf8(pair).unwrap())
            .collect::<Vec<_>>()
            .join(":");
        assert_eq!(
            match_app("com.example.bank", &coloned, &saved),
            AppMatch::Offers(vec!["bank".to_string()])
        );
        assert_eq!(
            match_app("com.example.bank", CERT_B, &saved),
            AppMatch::SignerChanged {
                saved: CERT_A.to_string(),
                seen: CERT_B.to_string(),
                ids: vec!["bank".to_string()],
            }
        );
        assert_eq!(match_app("com.other.bank", CERT_A, &saved), AppMatch::None);
        assert_eq!(match_app("com.example.bank", "zz", &saved), AppMatch::None);
    }

    #[test]
    fn several_matching_logins_are_all_offered() {
        let saved = [
            web("one", "example.com"),
            web("two", "example.com"),
            web("other", "other.example"),
        ];
        assert_eq!(
            match_web("accounts.example.com", &saved),
            vec!["one".to_string(), "two".to_string()]
        );
    }

    #[test]
    fn unauthenticated_fill_carries_no_secret() {
        let offer = unauthenticated_fill();
        let rendered = format!("{offer:?}");
        assert!(offer.requires_authentication);
        assert_eq!(offer.presentation, "Keyvault");
        assert!(!rendered.to_ascii_lowercase().contains("password"));
        assert!(!rendered.to_ascii_lowercase().contains("username"));
        assert!(!rendered.contains("secret"));
    }

    #[test]
    fn a_web_domain_does_not_offer_the_browser_login() {
        let apps = [app("chrome-login", "com.android.chrome", CERT_A)];
        let webs = [web("bank", "example.com")];
        assert_eq!(
            decide_fill(
                "com.android.chrome",
                CERT_A,
                "login.example.com",
                &apps,
                &webs
            ),
            FillDecision::Offers(vec!["bank".to_string()])
        );
        assert_eq!(
            decide_fill("com.android.chrome", CERT_A, "paypa1.com", &apps, &webs),
            FillDecision::None
        );
        assert_eq!(
            decide_fill("com.android.chrome", CERT_A, "", &apps, &webs),
            FillDecision::Offers(vec!["chrome-login".to_string()])
        );
    }

    fn linked(id: &str, username: &str, package: &str, cert: &str, url: &str) -> LinkedLogin {
        LinkedLogin {
            id: id.to_string(),
            username: username.to_string(),
            package: package.to_string(),
            cert_sha256: cert.to_string(),
            url: url.to_string(),
        }
    }

    #[test]
    fn save_updates_the_same_username_and_creates_otherwise() {
        let saved = [
            linked(
                "web",
                "Ada@Example.com",
                "",
                "",
                "https://login.example.com/in",
            ),
            linked("app", "ada", "com.example.bank", CERT_A, ""),
        ];
        assert_eq!(
            plan_save(
                &SaveRequest {
                    package: "com.android.chrome".to_string(),
                    cert_sha256: CERT_B.to_string(),
                    host: "www.example.com".to_string(),
                    username: "ada@example.com".to_string(),
                },
                &saved,
            ),
            SavePlan::Update("web".to_string())
        );
        assert_eq!(
            plan_save(
                &SaveRequest {
                    package: "com.android.chrome".to_string(),
                    cert_sha256: CERT_A.to_string(),
                    host: "paypa1.com".to_string(),
                    username: "ada@example.com".to_string(),
                },
                &saved,
            ),
            SavePlan::Create
        );
        assert_eq!(
            plan_save(
                &SaveRequest {
                    package: "com.example.bank".to_string(),
                    cert_sha256: CERT_A.to_string(),
                    host: String::new(),
                    username: "Ada".to_string(),
                },
                &saved,
            ),
            SavePlan::Update("app".to_string())
        );
        assert_eq!(
            plan_save(
                &SaveRequest {
                    package: "com.example.bank".to_string(),
                    cert_sha256: CERT_B.to_string(),
                    host: String::new(),
                    username: "ada".to_string(),
                },
                &saved,
            ),
            SavePlan::Create
        );
        assert_eq!(
            plan_save(
                &SaveRequest {
                    package: "com.example.bank".to_string(),
                    cert_sha256: CERT_A.to_string(),
                    host: String::new(),
                    username: "other".to_string(),
                },
                &saved,
            ),
            SavePlan::Create
        );
    }

    #[test]
    fn signature_history_names_the_change_and_not_a_password() {
        let line = signature_history_line(1_577_836_800_000);
        assert_eq!(
            line,
            "2020-01-01 00:00:00 UTC Trusted a new signing certificate"
        );
        assert!(!line.to_ascii_lowercase().contains("password"));
        let stored = append_history("2020-01-01 00:00:00 UTC Created", &line);
        assert!(stored.contains("Trusted a new signing certificate"));
        assert!(!stored.contains("s3cret"));
    }
}
