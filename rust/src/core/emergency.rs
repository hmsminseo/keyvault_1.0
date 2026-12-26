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
    pub(crate) sync_provider: String,
    pub(crate) sync_location: String,
}

pub(crate) fn render_pdf(kit: &EmergencyKit) -> Result<Vec<u8>, Error> {
    if kit.vault_id.trim().is_empty() {
        return Err(Error::InvalidInput);
    }
    let lines = kit_lines(kit);
    build_pdf(&lines)
}

fn kit_lines(kit: &EmergencyKit) -> Vec<String> {
    let provider = if kit.sync_provider.trim().is_empty() {
        if kit.locale_ko {
            "이 기기만".to_string()
        } else {
            "This device only".to_string()
        }
    } else {
        kit.sync_provider.clone()
    };
    let location = if kit.sync_location.trim().is_empty() {
        if kit.locale_ko {
            "동기화 폴더 없음".to_string()
        } else {
            "No sync folder".to_string()
        }
    } else {
        kit.sync_location.clone()
    };
    let vault_name = sanitize_kit_text(&kit.vault_name);
    let vault_id = sanitize_kit_text(&kit.vault_id);
    let created = sanitize_kit_text(&kit.created);
    let provider = sanitize_kit_text(&provider);
    let location = sanitize_kit_text(&location);
    if kit.locale_ko {
        vec![
            "Keyvault 비상 키트".to_string(),
            String::new(),
            format!("금고 이름: {vault_name}"),
            format!("Vault ID: {vault_id}"),
            format!("만든 날짜: {created}"),
            format!("동기화: {provider}"),
            format!("위치: {location}"),
            String::new(),
            "이 종이는 오프라인 복구용입니다. 안전한 곳에 보관하세요.".to_string(),
            "마스터 비밀번호와 복구 키는 인쇄되지 않습니다. 직접 적어 두세요.".to_string(),
            String::new(),
            "마스터 비밀번호: ______________________________".to_string(),
            String::new(),
            "복구 키 (있다면): ______________________________".to_string(),
            String::new(),
            "복구 방법:".to_string(),
            "1. Keyvault를 열고 암호화된 금고 파일 또는 .kvbackup을 고릅니다.".to_string(),
            "2. 백업 비밀번호가 있으면 먼저 입력합니다.".to_string(),
            "3. 위에 적은 마스터 비밀번호를 입력합니다.".to_string(),
            "4. 마스터 비밀번호를 잊었다면 복구 키를 사용합니다.".to_string(),
            "5. 동기화 위치가 있다면 그 폴더의 vault.keyvault도 복원할 수 있습니다.".to_string(),
            "6. 이 종이와 금고 파일을 함께 두지 마세요.".to_string(),
        ]
    } else {
        vec![
            "Keyvault Emergency Kit".to_string(),
            String::new(),
            format!("Vault name: {vault_name}"),
            format!("Vault ID: {vault_id}"),
            format!("Created: {created}"),
            format!("Sync: {provider}"),
            format!("Location: {location}"),
            String::new(),
            "Keep this sheet offline in a safe place.".to_string(),
            "The master password and recovery key are not printed. Write them by hand.".to_string(),
            String::new(),
            "Master password: ______________________________".to_string(),
            String::new(),
            "Recovery key (if you made one): ________________".to_string(),
            String::new(),
            "Recovery steps:".to_string(),
            "1. Open Keyvault and choose the encrypted vault file or a .kvbackup archive."
                .to_string(),
            "2. If the archive asks for a backup password, enter that first.".to_string(),
            "3. Enter the master password you wrote above.".to_string(),
            "4. If you forget it, use the recovery key.".to_string(),
            "5. If a sync location is listed, vault.keyvault in that folder can also restore."
                .to_string(),
            "6. Do not store this sheet with the vault file.".to_string(),
        ]
    }
}

/// Minimal PDF 1.4 writer. Latin uses Helvetica. Korean embeds a subset
/// Pretendard TrueType font with Identity-H and a ToUnicode map.
fn sanitize_kit_text(text: &str) -> String {
    text.chars()
        .map(|ch| if ch.is_control() { ' ' } else { ch })
        .collect()
}

fn build_pdf(lines: &[String]) -> Result<Vec<u8>, Error> {
    let needs_unicode = lines.iter().any(|line| !line.is_ascii());
    let font = if needs_unicode {
        Some(TtfFont::load(PRETENDARD_PDF).map_err(|_| Error::InvalidInput)?)
    } else {
        None
    };
    let mut content = String::from("BT\n/F1 16 Tf\n50 780 Td\n");
    for (index, line) in lines.iter().enumerate() {
        if index == 1 {
            content.push_str("/F1 11 Tf\n");
        }
        content.push_str("0 -18 Td\n");
        if line.is_empty() {
            continue;
        }
        if let Some(ttf) = font.as_ref() {
            content.push_str(&format!("<{}> Tj\n", ttf.encode_line(line)));
        } else {
            content.push_str(&format!("({}) Tj\n", pdf_escape(line)));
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
    if let Some(ttf) = font.as_ref() {
        ttf.push_font_objects(&mut objects);
    } else {
        objects.push(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>".to_vec());
    }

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
    Ok(pdf)
}

const PRETENDARD_PDF: &[u8] = include_bytes!("../../../assets/fonts/Pretendard-Regular-pdf.ttf");

struct TtfFont {
    bytes: &'static [u8],
    units_per_em: u16,
    ascent: i16,
    descent: i16,
    bbox: [i16; 4],
    advances: Vec<u16>,
    cmap: Vec<(u32, u16)>,
}

impl TtfFont {
    fn load(bytes: &'static [u8]) -> Result<Self, ()> {
        let tables = ttf_tables(bytes)?;
        let head = table_bytes(bytes, &tables, b"head")?;
        let hhea = table_bytes(bytes, &tables, b"hhea")?;
        let maxp = table_bytes(bytes, &tables, b"maxp")?;
        let hmtx = table_bytes(bytes, &tables, b"hmtx")?;
        let cmap = table_bytes(bytes, &tables, b"cmap")?;
        if head.len() < 54 || hhea.len() < 36 || maxp.len() < 6 {
            return Err(());
        }
        let units_per_em = u16_at(head, 18)?;
        if units_per_em == 0 {
            return Err(());
        }
        let bbox = [
            i16_at(head, 36)?,
            i16_at(head, 38)?,
            i16_at(head, 40)?,
            i16_at(head, 42)?,
        ];
        let ascent = i16_at(hhea, 4)?;
        let descent = i16_at(hhea, 6)?;
        let num_glyphs = u16_at(maxp, 4)?;
        let metric_count = u16_at(hhea, 34)? as usize;
        if metric_count == 0 || hmtx.len() < metric_count * 4 {
            return Err(());
        }
        let mut advances = vec![0u16; num_glyphs as usize];
        for (index, slot) in advances.iter_mut().enumerate() {
            let metric = index.min(metric_count - 1);
            *slot = u16_at(hmtx, metric * 4)?;
        }
        Ok(Self {
            bytes,
            units_per_em,
            ascent,
            descent,
            bbox,
            advances,
            cmap: parse_cmap(cmap)?,
        })
    }

    fn glyph(&self, ch: char) -> u16 {
        let found = self.glyph_id(ch);
        if found != 0 {
            return found;
        }
        if ch == '?' {
            0
        } else {
            self.glyph_id('?')
        }
    }

    fn glyph_id(&self, ch: char) -> u16 {
        let needle = ch as u32;
        self.cmap
            .binary_search_by_key(&needle, |entry| entry.0)
            .ok()
            .map(|index| self.cmap[index].1)
            .unwrap_or(0)
    }

    fn encode_line(&self, line: &str) -> String {
        let mut out = String::new();
        for ch in line.chars() {
            out.push_str(&format!("{:04X}", self.glyph(ch)));
        }
        out
    }

    fn pdf_width(&self, glyph: u16) -> u32 {
        let advance = self.advances.get(glyph as usize).copied().unwrap_or(0) as u32;
        (advance * 1000) / u32::from(self.units_per_em)
    }

    fn push_font_objects(&self, objects: &mut Vec<Vec<u8>>) {
        let to_unicode = self.to_unicode_cmap();
        let mut widths = String::from("[");
        for glyph in 0..self.advances.len() as u16 {
            if glyph > 0 {
                widths.push(' ');
            }
            widths.push_str(&self.pdf_width(glyph).to_string());
        }
        widths.push(']');
        let scale = |value: i16| (i32::from(value) * 1000) / i32::from(self.units_per_em);
        objects.push(
            b"<< /Type /Font /Subtype /Type0 /BaseFont /Pretendard /Encoding /Identity-H /DescendantFonts [6 0 R] /ToUnicode 9 0 R >>"
                .to_vec(),
        );
        objects.push(
            format!(
                "<< /Type /Font /Subtype /CIDFontType2 /BaseFont /Pretendard /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> /FontDescriptor 7 0 R /DW 1000 /W [0 {widths}] /CIDToGIDMap /Identity >>"
            )
            .into_bytes(),
        );
        objects.push(
            format!(
                "<< /Type /FontDescriptor /FontName /Pretendard /Flags 4 /FontBBox [{} {} {} {}] /ItalicAngle 0 /Ascent {} /Descent {} /CapHeight {} /StemV 80 /FontFile2 8 0 R >>",
                scale(self.bbox[0]),
                scale(self.bbox[1]),
                scale(self.bbox[2]),
                scale(self.bbox[3]),
                scale(self.ascent),
                scale(self.descent),
                scale(self.ascent),
            )
            .into_bytes(),
        );
        let mut font_file = format!(
            "<< /Length {} /Length1 {} >>\nstream\n",
            self.bytes.len(),
            self.bytes.len()
        )
        .into_bytes();
        font_file.extend_from_slice(self.bytes);
        font_file.extend_from_slice(b"\nendstream");
        objects.push(font_file);
        let mut cmap_stream = format!("<< /Length {} >>\nstream\n", to_unicode.len()).into_bytes();
        cmap_stream.extend_from_slice(to_unicode.as_bytes());
        cmap_stream.extend_from_slice(b"\nendstream");
        objects.push(cmap_stream);
    }

    fn to_unicode_cmap(&self) -> String {
        let mut pairs = Vec::new();
        for (scalar, glyph) in &self.cmap {
            if *glyph == 0 {
                continue;
            }
            if let Some(ch) = char::from_u32(*scalar) {
                let mut utf16 = String::new();
                for unit in ch.encode_utf16(&mut [0u16; 2]) {
                    utf16.push_str(&format!("{unit:04X}"));
                }
                pairs.push((*glyph, utf16));
            }
        }
        pairs.sort_by_key(|pair| pair.0);
        pairs.dedup_by_key(|pair| pair.0);
        let mut out = String::from(
            "/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n/CMapName /Adobe-Identity-UCS def\n/CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n",
        );
        for chunk in pairs.chunks(100) {
            out.push_str(&format!("{} beginbfchar\n", chunk.len()));
            for (glyph, utf16) in chunk {
                out.push_str(&format!("<{glyph:04X}> <{utf16}>\n"));
            }
            out.push_str("endbfchar\n");
        }
        out.push_str("endcmap\nCMapName currentdict /CMap defineresource pop\nend\nend\n");
        out
    }
}

fn ttf_tables(bytes: &[u8]) -> Result<Vec<([u8; 4], usize, usize)>, ()> {
    if bytes.len() < 12 {
        return Err(());
    }
    let count = u16_at(bytes, 4)? as usize;
    let mut tables = Vec::with_capacity(count);
    for index in 0..count {
        let offset = 12 + index * 16;
        if offset + 16 > bytes.len() {
            return Err(());
        }
        let mut tag = [0u8; 4];
        tag.copy_from_slice(&bytes[offset..offset + 4]);
        let start = u32_at(bytes, offset + 8)? as usize;
        let len = u32_at(bytes, offset + 12)? as usize;
        tables.push((tag, start, len));
    }
    Ok(tables)
}

fn table_bytes<'a>(
    bytes: &'a [u8],
    tables: &[([u8; 4], usize, usize)],
    tag: &[u8; 4],
) -> Result<&'a [u8], ()> {
    let (_, start, len) = tables.iter().find(|entry| &entry.0 == tag).ok_or(())?;
    let end = start.checked_add(*len).ok_or(())?;
    bytes.get(*start..end).ok_or(())
}

fn parse_cmap(cmap: &[u8]) -> Result<Vec<(u32, u16)>, ()> {
    if cmap.len() < 4 {
        return Err(());
    }
    let count = u16_at(cmap, 2)? as usize;
    let mut chosen = None;
    for index in 0..count {
        let offset = 4 + index * 8;
        let platform = u16_at(cmap, offset)?;
        let encoding = u16_at(cmap, offset + 2)?;
        let sub = u32_at(cmap, offset + 4)? as usize;
        if (platform == 3 && (encoding == 1 || encoding == 10)) || (platform == 0) {
            chosen = Some(sub);
            if platform == 3 && encoding == 10 {
                break;
            }
        }
    }
    let sub = chosen.ok_or(())?;
    let format = u16_at(cmap, sub)?;
    let mut pairs = match format {
        4 => parse_cmap_format4(cmap, sub)?,
        12 => parse_cmap_format12(cmap, sub)?,
        _ => return Err(()),
    };
    pairs.sort_by_key(|entry| entry.0);
    pairs.dedup_by_key(|entry| entry.0);
    Ok(pairs)
}

fn parse_cmap_format4(cmap: &[u8], sub: usize) -> Result<Vec<(u32, u16)>, ()> {
    let seg_count = (u16_at(cmap, sub + 6)? / 2) as usize;
    let end_off = sub + 14;
    let start_off = end_off + seg_count * 2 + 2;
    let delta_off = start_off + seg_count * 2;
    let range_off = delta_off + seg_count * 2;
    let mut pairs = Vec::new();
    for index in 0..seg_count {
        let end = u16_at(cmap, end_off + index * 2)?;
        let start = u16_at(cmap, start_off + index * 2)?;
        let delta = i16_at(cmap, delta_off + index * 2)?;
        let range = u16_at(cmap, range_off + index * 2)?;
        if start == 0xFFFF && end == 0xFFFF {
            continue;
        }
        for scalar in start..=end {
            let glyph = if range == 0 {
                (i32::from(scalar) + i32::from(delta)) as u16
            } else {
                let glyph_off =
                    range_off + index * 2 + range as usize + usize::from(scalar - start) * 2;
                let raw = u16_at(cmap, glyph_off)?;
                if raw == 0 {
                    0
                } else {
                    (i32::from(raw) + i32::from(delta)) as u16
                }
            };
            if glyph != 0 {
                pairs.push((u32::from(scalar), glyph));
            }
        }
    }
    Ok(pairs)
}

fn parse_cmap_format12(cmap: &[u8], sub: usize) -> Result<Vec<(u32, u16)>, ()> {
    let groups = u32_at(cmap, sub + 12)? as usize;
    let mut pairs = Vec::new();
    for index in 0..groups {
        let offset = sub + 16 + index * 12;
        let start = u32_at(cmap, offset)?;
        let end = u32_at(cmap, offset + 4)?;
        let start_glyph = u32_at(cmap, offset + 8)?;
        for scalar in start..=end {
            let glyph = start_glyph + (scalar - start);
            if glyph != 0 && glyph <= u32::from(u16::MAX) {
                pairs.push((scalar, glyph as u16));
            }
        }
    }
    Ok(pairs)
}

fn u16_at(bytes: &[u8], offset: usize) -> Result<u16, ()> {
    let slice = bytes.get(offset..offset + 2).ok_or(())?;
    Ok(u16::from_be_bytes([slice[0], slice[1]]))
}

fn i16_at(bytes: &[u8], offset: usize) -> Result<i16, ()> {
    Ok(u16_at(bytes, offset)? as i16)
}

fn u32_at(bytes: &[u8], offset: usize) -> Result<u32, ()> {
    let slice = bytes.get(offset..offset + 4).ok_or(())?;
    Ok(u32::from_be_bytes([slice[0], slice[1], slice[2], slice[3]]))
}

fn pdf_escape(text: &str) -> String {
    let mut out = String::new();
    for ch in text.chars() {
        match ch {
            '\\' => out.push_str("\\\\"),
            '(' => out.push_str("\\("),
            ')' => out.push_str("\\)"),
            '\r' => out.push_str("\\r"),
            '\n' => out.push_str("\\n"),
            ch if ch.is_control() => out.push(' '),
            _ => out.push(ch),
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample(locale_ko: bool) -> EmergencyKit {
        EmergencyKit {
            vault_name: if locale_ko {
                "개인".to_string()
            } else {
                "Personal".to_string()
            },
            vault_id: if locale_ko {
                "vault-ko".to_string()
            } else {
                "abc-123".to_string()
            },
            created: "2026-12-23".to_string(),
            locale_ko,
            sync_provider: "Local folder".to_string(),
            sync_location: "Documents/Keyvault".to_string(),
        }
    }

    #[test]
    fn pdf_contains_vault_identity_and_never_a_password() {
        let pdf = render_pdf(&sample(false)).unwrap();
        assert!(pdf.starts_with(b"%PDF-1.4"));
        let text = String::from_utf8_lossy(&pdf);
        assert!(text.contains("Personal"));
        assert!(text.contains("abc-123"));
        assert!(text.contains("2026-12-23"));
        assert!(text.contains("Documents/Keyvault"));
        assert!(text.contains("Master password:"));
        assert!(!text.contains("correct horse"));
        assert!(text.contains("%%EOF"));
    }

    #[test]
    fn korean_kit_is_localized() {
        let pdf = render_pdf(&sample(true)).unwrap();
        let text = String::from_utf8_lossy(&pdf);
        assert!(text.contains("/FontFile2"));
        assert!(text.contains("/Identity-H"));
        assert!(text.contains("beginbfchar"));
        let font = TtfFont::load(PRETENDARD_PDF).unwrap();
        assert_ne!(font.glyph('비'), 0);
        assert_ne!(font.glyph('한'), 0);
        assert!(text.contains(&font.encode_line("vault-ko")));
        assert!(text.contains(&font.encode_line("비상")));
        assert!(!text.contains("correct horse"));
    }

    #[test]
    fn rejects_empty_vault_id() {
        let mut kit = sample(false);
        kit.vault_id.clear();
        assert!(render_pdf(&kit).is_err());
    }

    #[test]
    fn vault_name_control_characters_cannot_break_the_pdf() {
        let mut kit = sample(false);
        kit.vault_name = "Name)\nBT /F1 12 Tf (pwned)".to_string();
        let pdf = render_pdf(&kit).unwrap();
        let text = String::from_utf8_lossy(&pdf);
        assert!(text.contains("Vault name: Name\\) BT /F1 12 Tf \\(pwned\\)"));
        assert!(!text.contains("\nBT /F1 12 Tf (pwned)"));
        assert!(text.contains("%%EOF"));
    }

    #[test]
    fn missing_glyphs_fall_back_to_question_marks() {
        let mut kit = sample(false);
        kit.vault_name = "Vault مرحبا".to_string();
        let pdf = render_pdf(&kit).unwrap();
        let text = String::from_utf8_lossy(&pdf);
        assert!(text.contains("/Identity-H"));
        let font = TtfFont::load(PRETENDARD_PDF).unwrap();
        assert_ne!(font.glyph('?'), 0);
        assert!(text.contains(&font.encode_line("Vault ?????")));
        assert!(!text.contains("correct horse"));
    }
}
