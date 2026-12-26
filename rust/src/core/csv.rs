//! Small CSV reader. Quoted commas, doubled quotes, and CRLF are enough
//! for password-manager exports. No extra crate.

use super::error::Error;

pub(crate) const MAX_FIELD_CHARS: usize = 8_192;
pub(crate) const MAX_ROWS: usize = 10_000;

pub(crate) fn parse(text: &str) -> Result<Vec<Vec<String>>, Error> {
    parse_delimited(text, detect_delimiter(text))
}

/// Tab when the first line has more tabs than commas outside quotes.
pub(crate) fn detect_delimiter(text: &str) -> char {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let mut commas = 0usize;
    let mut tabs = 0usize;
    let mut in_quotes = false;
    for ch in text.chars() {
        if ch == '"' {
            in_quotes = !in_quotes;
            continue;
        }
        if in_quotes {
            continue;
        }
        if ch == '\n' || ch == '\r' {
            break;
        }
        if ch == ',' {
            commas += 1;
        } else if ch == '\t' {
            tabs += 1;
        }
    }
    if tabs > commas {
        '\t'
    } else {
        ','
    }
}

pub(crate) fn parse_delimited(text: &str, delimiter: char) -> Result<Vec<Vec<String>>, Error> {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let mut rows = Vec::new();
    let mut row = Vec::new();
    let mut field = String::new();
    let mut chars = text.chars().peekable();
    let mut in_quotes = false;
    let mut row_started = false;

    while let Some(ch) = chars.next() {
        row_started = true;
        if in_quotes {
            if ch == '"' {
                if chars.peek() == Some(&'"') {
                    chars.next();
                    push_char(&mut field, '"')?;
                } else {
                    in_quotes = false;
                }
            } else {
                push_char(&mut field, ch)?;
            }
            continue;
        }
        match ch {
            '"' if field.is_empty() => in_quotes = true,
            ch if ch == delimiter => {
                row.push(take_field(&mut field));
            }
            '\n' => {
                row.push(take_field(&mut field));
                push_row(&mut rows, &mut row)?;
                row_started = false;
            }
            '\r' => {
                if chars.peek() == Some(&'\n') {
                    chars.next();
                }
                row.push(take_field(&mut field));
                push_row(&mut rows, &mut row)?;
                row_started = false;
            }
            _ => push_char(&mut field, ch)?,
        }
    }
    if in_quotes {
        return Err(Error::InvalidInput);
    }
    if row_started || !field.is_empty() || !row.is_empty() {
        row.push(take_field(&mut field));
        push_row(&mut rows, &mut row)?;
    }
    Ok(rows)
}

fn push_char(field: &mut String, ch: char) -> Result<(), Error> {
    if field.chars().count() >= MAX_FIELD_CHARS {
        return Err(Error::TooLarge);
    }
    field.push(ch);
    Ok(())
}

fn take_field(field: &mut String) -> String {
    let value = field.clone();
    field.clear();
    value
}

fn push_row(rows: &mut Vec<Vec<String>>, row: &mut Vec<String>) -> Result<(), Error> {
    if rows.len() >= MAX_ROWS {
        row.clear();
        return Err(Error::TooLarge);
    }
    rows.push(std::mem::take(row));
    Ok(())
}

pub(crate) fn header_map(header: &[String]) -> Vec<String> {
    header
        .iter()
        .map(|cell| {
            cell.trim()
                .trim_start_matches('\u{feff}')
                .to_ascii_lowercase()
                .replace([' ', '-'], "_")
        })
        .collect()
}

pub(crate) fn column<'a>(headers: &[String], row: &'a [String], names: &[&str]) -> &'a str {
    for name in names {
        if let Some(index) = headers.iter().position(|header| header == name) {
            if let Some(value) = row.get(index) {
                return value.as_str();
            }
        }
    }
    ""
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quoted_commas_and_korean_survive() {
        let rows = parse(
            "name,url,username,password\n\"은행, 본점\",https://bank.example,한글,\"p,ass\"\n",
        )
        .unwrap();
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[1][0], "은행, 본점");
        assert_eq!(rows[1][2], "한글");
        assert_eq!(rows[1][3], "p,ass");
    }

    #[test]
    fn doubled_quotes_and_crlf() {
        let rows = parse("a,b\r\n\"he said \"\"hi\"\"\",2\r\n").unwrap();
        assert_eq!(rows[1][0], "he said \"hi\"");
        assert_eq!(rows[1][1], "2");
    }

    #[test]
    fn unclosed_quote_is_rejected() {
        assert!(parse("a,\"unterminated").is_err());
    }

    #[test]
    fn bom_and_multiline_quoted_fields_are_read() {
        let rows = parse("\u{feff}name,note\nBank,\"line1\nline2\"\n").unwrap();
        assert_eq!(rows[0][0], "name");
        assert_eq!(rows[1][1], "line1\nline2");
    }

    #[test]
    fn tab_separated_rows_are_read() {
        let rows =
            parse("name\turl\tusername\tpassword\nBank\thttps://bank.example\tada\tsecret\n")
                .unwrap();
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[1][0], "Bank");
        assert_eq!(rows[1][2], "ada");
        assert_eq!(detect_delimiter("a\tb\tc\n"), '\t');
        assert_eq!(detect_delimiter("a,b,c\n"), ',');
    }
}
