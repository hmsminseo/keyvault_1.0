//! Samsung Pass CSV exports. Comma and tab variants, English and Korean headers.

use super::super::csv;
use super::super::error::Error;
use super::{parse_login_csv_rows, CsvColumns, ImportSource, ParsedImport};

pub(crate) fn looks_like(text: &str) -> bool {
    let Ok(rows) = csv::parse(text) else {
        return false;
    };
    let Some(header) = rows.first() else {
        return false;
    };
    let headers = csv::header_map(header);
    let has_password = headers
        .iter()
        .any(|name| matches!(name.as_str(), "password" | "passwd" | "비밀번호" | "암호"));
    let samsung_marker = headers.iter().any(|name| {
        matches!(
            name.as_str(),
            "id" | "login_id" | "memo" | "아이디" | "메모" | "사이트" | "웹사이트" | "제목"
        )
    });
    let chrome_marker = headers.iter().any(|name| name == "username")
        && headers.iter().any(|name| name == "url" || name == "origin");
    has_password && samsung_marker && !chrome_marker
}

pub(crate) fn parse(text: &str) -> Result<ParsedImport, Error> {
    let rows = csv::parse(text)?;
    parse_login_csv_rows(
        ImportSource::Samsung,
        &rows,
        CsvColumns {
            titles: &["title", "name", "제목", "이름"],
            urls: &["url", "website", "origin", "사이트", "웹사이트", "주소"],
            users: &["username", "user", "id", "login_id", "아이디", "사용자"],
            passwords: &["password", "passwd", "비밀번호", "암호"],
            notes: &["note", "notes", "memo", "메모", "노트"],
            totps: &["totp", "otp"],
        },
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::import::parse_export;

    #[test]
    fn samsung_csv_reads_english_headers() {
        let csv = "title,url,id,password,memo\nBank,https://bank.example,ada,secret,note\n";
        assert!(looks_like(csv));
        let parsed = parse_export(ImportSource::Samsung, csv.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "Bank");
        assert_eq!(parsed.logins[0].username, "ada");
        assert_eq!(parsed.logins[0].password, "secret");
        assert_eq!(parsed.logins[0].notes, "note");
    }

    #[test]
    fn samsung_tab_and_korean_headers() {
        let csv = "제목\t웹사이트\t아이디\t비밀번호\t메모\n은행\thttps://bank.example\t한글\t비밀\t메모값\n";
        let parsed = parse_export(ImportSource::Samsung, csv.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "은행");
        assert_eq!(parsed.logins[0].username, "한글");
        assert_eq!(parsed.logins[0].password, "비밀");
    }
}
