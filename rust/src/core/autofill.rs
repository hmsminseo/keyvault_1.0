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
    AppMatch::SignerChanged {
        saved: saved_cert,
        seen,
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
}
