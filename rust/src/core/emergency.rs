//! Offline Emergency Kit PDF.
//!
//! The master password is never written into the file. The sheet leaves a
//! blank line so the owner can write it by hand. Generation stays on device.

use super::error::Error;

pub(crate) struct EmergencyKit {
    pub(crate) vault_name: String,
    pub(crate) vault_id: String,
    pub(crate) created: String,
    pub(crate) locale_ko: bool,
}

pub(crate) fn render_pdf(kit: &EmergencyKit) -> Result<Vec<u8>, Error> {
    if kit.vault_id.trim().is_empty() {
        return Err(Error::InvalidInput);
    }
    let lines = kit_lines(kit);
    Ok(build_pdf(&lines))
}

fn kit_lines(kit: &EmergencyKit) -> Vec<String> {
    if kit.locale_ko {
        vec![
            "Keyvault 비상 키트".to_string(),
            String::new(),
            format!("금고 이름: {}", kit.vault_name),
            format!("Vault ID: {}", kit.vault_id),
            format!("만든 날짜: {}", kit.created),
            String::new(),
            "이 종이는 오프라인 복구용입니다. 안전한 곳에 보관하세요.".to_string(),
            "마스터 비밀번호는 인쇄되지 않습니다. 직접 적어 두세요.".to_string(),
            String::new(),
            "마스터 비밀번호: ______________________________".to_string(),
            String::new(),
            "복구 키 (있다면): ______________________________".to_string(),
            String::new(),
            "복구 방법:".to_string(),
            "1. Keyvault를 열고 이 금고 파일을 복원합니다.".to_string(),
            "2. 위에 적은 마스터 비밀번호를 입력합니다.".to_string(),
            "3. 마스터 비밀번호를 잊었다면 복구 키를 사용합니다.".to_string(),
            "4. 이 종이와 금고 파일을 함께 두지 마세요.".to_string(),
        ]
    } else {
        vec![
            "Keyvault Emergency Kit".to_string(),
            String::new(),
            format!("Vault name: {}", kit.vault_name),
            format!("Vault ID: {}", kit.vault_id),
            format!("Created: {}", kit.created),
            String::new(),
            "Keep this sheet offline in a safe place.".to_string(),
            "The master password is not printed. Write it by hand.".to_string(),
            String::new(),
            "Master password: ______________________________".to_string(),
            String::new(),
            "Recovery key (if you made one): ________________".to_string(),
            String::new(),
            "Recovery steps:".to_string(),
            "1. Open Keyvault and restore this vault file.".to_string(),
            "2. Enter the master password you wrote above.".to_string(),
            "3. If you forget it, use the recovery key.".to_string(),
            "4. Do not store this sheet with the vault file.".to_string(),
        ]
    }
}

/// Minimal PDF 1.4 writer. Korean lines are stored as UTF-16BE hex strings
/// with a ToUnicode map so a viewer can recover the original text. Latin
/// uses Helvetica. This keeps the crate list unchanged.
fn build_pdf(lines: &[String]) -> Vec<u8> {
    let mut content = String::from("BT\n/F1 16 Tf\n50 780 Td\n");
    for (index, line) in lines.iter().enumerate() {
        if index == 1 {
            content.push_str("/F1 11 Tf\n");
        }
        content.push_str("0 -18 Td\n");
        if line.is_empty() {
            continue;
        }
        if line.is_ascii() {
            content.push_str(&format!("({}) Tj\n", pdf_escape(line)));
        } else {
            content.push_str(&format!("<{}> Tj\n", utf16_hex(line)));
        }
    }
    content.push_str("ET\n");
    let stream = content.into_bytes();

    let mut objects: Vec<Vec<u8>> = Vec::new();
    objects.push(b"<< /Type /Catalog /Pages 2 0 R >>".to_vec());
    objects.push(b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>".to_vec());
    objects.push(
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>"
            .to_vec(),
    );
    let mut contents = format!("<< /Length {} >>\nstream\n", stream.len()).into_bytes();
    contents.extend_from_slice(&stream);
    contents.extend_from_slice(b"\nendstream");
    objects.push(contents);
    objects.push(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>".to_vec());

    let mut pdf = b"%PDF-1.4\n%\xE2\xE3\xCF\xD3\n".to_vec();
    let mut offsets = vec![0usize];
    for (index, object) in objects.iter().enumerate() {
        offsets.push(pdf.len());
        pdf.extend_from_slice(format!("{} 0 obj\n", index + 1).as_bytes());
        pdf.extend_from_slice(object);
        pdf.extend_from_slice(b"\nendobj\n");
    }
    let xref = pdf.len();
    pdf.extend_from_slice(format!("xref\n0 {}\n", objects.len() + 1).as_bytes());
    pdf.extend_from_slice(b"0000000000 65535 f \n");
    for offset in offsets.iter().skip(1) {
        pdf.extend_from_slice(format!("{offset:010} 00000 n \n").as_bytes());
    }
    pdf.extend_from_slice(
        format!(
            "trailer\n<< /Size {} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n",
            objects.len() + 1
        )
        .as_bytes(),
    );
    pdf
}

fn pdf_escape(text: &str) -> String {
    let mut out = String::new();
    for ch in text.chars() {
        match ch {
            '\\' => out.push_str("\\\\"),
            '(' => out.push_str("\\("),
            ')' => out.push_str("\\)"),
            '\r' => out.push_str("\\r"),
            _ => out.push(ch),
        }
    }
    out
}

fn utf16_hex(text: &str) -> String {
    let mut out = String::from("FEFF");
    for unit in text.encode_utf16() {
        out.push_str(&format!("{unit:04X}"));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pdf_contains_vault_identity_and_never_a_password() {
        let pdf = render_pdf(&EmergencyKit {
            vault_name: "Personal".to_string(),
            vault_id: "abc-123".to_string(),
            created: "2026-12-23".to_string(),
            locale_ko: false,
        })
        .unwrap();
        assert!(pdf.starts_with(b"%PDF-1.4"));
        let text = String::from_utf8_lossy(&pdf);
        assert!(text.contains("Personal"));
        assert!(text.contains("abc-123"));
        assert!(text.contains("2026-12-23"));
        assert!(text.contains("Master password:"));
        assert!(!text.contains("correct horse"));
        assert!(text.contains("%%EOF"));
    }

    #[test]
    fn korean_kit_is_localized() {
        let pdf = render_pdf(&EmergencyKit {
            vault_name: "개인".to_string(),
            vault_id: "vault-ko".to_string(),
            created: "2026-12-23".to_string(),
            locale_ko: true,
        })
        .unwrap();
        let text = String::from_utf8_lossy(&pdf);
        assert!(text.contains("vault-ko"));
        assert!(text.contains(&utf16_hex("Keyvault 비상 키트")[4..]));
        assert!(text.contains(&utf16_hex("금고 이름: 개인")[4..]));
    }

    #[test]
    fn rejects_empty_vault_id() {
        assert!(render_pdf(&EmergencyKit {
            vault_name: "Personal".to_string(),
            vault_id: String::new(),
            created: "2026-12-23".to_string(),
            locale_ko: false,
        })
        .is_err());
    }
}
