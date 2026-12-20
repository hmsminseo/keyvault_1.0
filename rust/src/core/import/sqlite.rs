//! Bounded read-only SQLite 3 table reader. No C SQLite.

use super::super::error::Error;

const MAX_PAGES: usize = 65_536;
const MAX_ROWS: usize = 200_000;
const SQLITE_MAGIC: &[u8] = b"SQLite format 3\0";

fn stage(code: &'static str) -> Error {
    Error::InvalidInputStage(code)
}

pub(crate) fn is_sqlite(bytes: &[u8]) -> bool {
    bytes.starts_with(SQLITE_MAGIC)
}

#[derive(Clone, Debug)]
pub(crate) enum SqlValue {
    Null,
    Int(i64),
    Real(f64),
    Text(String),
    Blob(Vec<u8>),
}

impl SqlValue {
    pub(crate) fn as_text(&self) -> String {
        match self {
            Self::Null => String::new(),
            Self::Int(v) => v.to_string(),
            Self::Real(v) => v.to_string(),
            Self::Text(v) => v.clone(),
            Self::Blob(v) => String::from_utf8_lossy(v).into_owned(),
        }
    }

    pub(crate) fn as_i64(&self) -> i64 {
        match self {
            Self::Int(v) => *v,
            Self::Text(v) => v.parse().unwrap_or(0),
            _ => 0,
        }
    }

    pub(crate) fn as_blob(&self) -> Vec<u8> {
        match self {
            Self::Blob(v) => v.clone(),
            Self::Text(v) => v.as_bytes().to_vec(),
            _ => Vec::new(),
        }
    }
}

pub(crate) struct SqliteDb<'a> {
    bytes: &'a [u8],
    page_size: usize,
    reserved: usize,
    header_pages: u32,
}

impl<'a> SqliteDb<'a> {
    pub(crate) fn open(bytes: &'a [u8]) -> Result<Self, Error> {
        if bytes.len() < 100 || !bytes.starts_with(SQLITE_MAGIC) {
            return Err(Error::WrongPassword);
        }
        let page_size = match u16::from_be_bytes([bytes[16], bytes[17]]) {
            1 => 65536,
            n if n >= 512 && n.is_power_of_two() => n as usize,
            _ => return Err(stage("enpass_sqlite_pagesize")),
        };
        if !bytes.len().is_multiple_of(page_size) || bytes.len() / page_size > MAX_PAGES {
            return Err(stage("enpass_sqlite_size"));
        }
        let reserved = bytes[20] as usize;
        if reserved >= page_size || page_size - reserved < 480 {
            return Err(stage("enpass_sqlite_reserved"));
        }
        let header_pages = u32::from_be_bytes([bytes[28], bytes[29], bytes[30], bytes[31]]);
        Ok(Self {
            bytes,
            page_size,
            reserved,
            header_pages,
        })
    }

    pub(crate) fn table(&self, name: &str) -> Result<Table, Error> {
        let master = self.read_table_pages(1)?;
        let mut columns = Vec::new();
        let mut root = None;
        for row in master {
            let kind = row
                .values
                .first()
                .map(SqlValue::as_text)
                .unwrap_or_default();
            let table = row.values.get(1).map(SqlValue::as_text).unwrap_or_default();
            if kind.eq_ignore_ascii_case("table") && table.eq_ignore_ascii_case(name) {
                let rootpage = row.values.get(3).map(SqlValue::as_i64).unwrap_or(0);
                // Virtual tables and views store rootpage 0. They are not
                // table b-trees, so walking page 0 would look out of range.
                if rootpage <= 0 {
                    continue;
                }
                root = Some(rootpage as u32);
                let sql = row.values.get(4).map(SqlValue::as_text).unwrap_or_default();
                columns = parse_columns(&sql);
                break;
            }
        }
        let root = root.ok_or_else(|| stage("enpass_sqlite_missing_table"))?;
        Ok(Table {
            columns,
            rows: self.read_table_pages(root)?,
        })
    }

    fn usable(&self) -> usize {
        self.page_size - self.reserved
    }

    fn total_pages(&self) -> u32 {
        (self.bytes.len() / self.page_size) as u32
    }

    fn page_oob(&self, site: &'static str, requested: u32) -> Error {
        Error::sqlite_page_oob(
            site,
            requested,
            self.total_pages(),
            self.header_pages,
            self.page_size as u32,
            self.reserved as u32,
        )
    }

    fn page(&self, number: u32, site: &'static str) -> Result<&[u8], Error> {
        if number == 0 || number > self.total_pages() {
            return Err(self.page_oob(site, number));
        }
        let start = (number as usize - 1)
            .checked_mul(self.page_size)
            .ok_or_else(|| self.page_oob(site, number))?;
        let end = start
            .checked_add(self.page_size)
            .ok_or_else(|| self.page_oob(site, number))?;
        self.bytes
            .get(start..end)
            .ok_or_else(|| self.page_oob(site, number))
    }

    fn read_table_pages(&self, root: u32) -> Result<Vec<Row>, Error> {
        let mut rows = Vec::new();
        let mut stack = vec![(root, "root")];
        let mut seen = 0usize;
        while let Some((page_no, site)) = stack.pop() {
            seen += 1;
            if seen > MAX_PAGES {
                return Err(Error::TooLarge);
            }
            let page = self.page(page_no, site)?;
            let header = if page_no == 1 { 100 } else { 0 };
            let kind = *page
                .get(header)
                .ok_or_else(|| stage("enpass_sqlite_btree_kind"))?;
            match kind {
                0x0d => self.read_leaf(page, header, &mut rows)?,
                0x05 => self.read_interior(page, header, &mut stack)?,
                _ => return Err(stage("enpass_sqlite_btree_kind")),
            }
            if rows.len() > MAX_ROWS {
                return Err(Error::TooLarge);
            }
        }
        Ok(rows)
    }

    fn cell_offset(&self, raw: u16) -> usize {
        // On a 65536-byte page the 16-bit value 0 means offset 65536.
        if raw == 0 && self.page_size == 65536 {
            65536
        } else {
            raw as usize
        }
    }

    fn read_interior(
        &self,
        page: &[u8],
        header: usize,
        stack: &mut Vec<(u32, &'static str)>,
    ) -> Result<(), Error> {
        let usable = self.usable();
        if header + 12 > usable {
            return Err(stage("enpass_sqlite_interior"));
        }
        let cells = u16::from_be_bytes([page[header + 3], page[header + 4]]) as usize;
        let right = u32::from_be_bytes([
            page[header + 8],
            page[header + 9],
            page[header + 10],
            page[header + 11],
        ]);
        if right == 0 {
            return Err(stage("enpass_sqlite_interior"));
        }
        stack.push((right, "int_r"));
        let ptrs = header + 12;
        for i in 0..cells {
            let ptr_at = ptrs + i * 2;
            if ptr_at + 2 > usable {
                return Err(stage("enpass_sqlite_interior"));
            }
            let cell = self.cell_offset(u16::from_be_bytes([page[ptr_at], page[ptr_at + 1]]));
            if cell == 0 || cell + 4 > usable {
                return Err(stage("enpass_sqlite_interior"));
            }
            let child =
                u32::from_be_bytes([page[cell], page[cell + 1], page[cell + 2], page[cell + 3]]);
            if child == 0 {
                return Err(stage("enpass_sqlite_interior"));
            }
            stack.push((child, "int_c"));
        }
        Ok(())
    }

    fn read_leaf(&self, page: &[u8], header: usize, rows: &mut Vec<Row>) -> Result<(), Error> {
        let usable = self.usable();
        if header + 8 > usable {
            return Err(stage("enpass_sqlite_leaf"));
        }
        let cells = u16::from_be_bytes([page[header + 3], page[header + 4]]) as usize;
        let ptrs = header + 8;
        for i in 0..cells {
            let ptr_at = ptrs + i * 2;
            if ptr_at + 2 > usable {
                return Err(stage("enpass_sqlite_leaf"));
            }
            let cell = self.cell_offset(u16::from_be_bytes([page[ptr_at], page[ptr_at + 1]]));
            if cell == 0 || cell >= usable {
                return Err(stage("enpass_sqlite_leaf"));
            }
            let payload = self.leaf_payload(page, cell)?;
            rows.push(parse_record(&payload)?);
        }
        Ok(())
    }

    fn leaf_payload(&self, page: &[u8], cell: usize) -> Result<Vec<u8>, Error> {
        let usable = self.usable();
        let (payload_len, n1) = read_varint(page, cell)?;
        let (_rowid, n2) = read_varint(page, cell + n1)?;
        let payload_len = payload_len as usize;
        if payload_len > 1_000_000 {
            return Err(Error::TooLarge);
        }
        if usable < 4 {
            return Err(stage("enpass_sqlite_overflow"));
        }
        let local = local_payload_size(payload_len, usable);
        let start = cell
            .checked_add(n1)
            .and_then(|n| n.checked_add(n2))
            .ok_or_else(|| stage("enpass_sqlite_leaf"))?;
        if start > usable {
            return Err(stage("enpass_sqlite_leaf"));
        }
        if local < payload_len {
            if start + local + 4 > usable {
                return Err(stage("enpass_sqlite_overflow"));
            }
        } else if start + local > usable {
            return Err(stage("enpass_sqlite_leaf"));
        }
        let local_end = start + local.min(payload_len);
        let mut payload = page
            .get(start..local_end)
            .ok_or_else(|| stage("enpass_sqlite_leaf"))?
            .to_vec();
        if local < payload_len {
            let overflow_at = start + local;
            let mut next = u32::from_be_bytes([
                *page
                    .get(overflow_at)
                    .ok_or_else(|| stage("enpass_sqlite_overflow"))?,
                *page
                    .get(overflow_at + 1)
                    .ok_or_else(|| stage("enpass_sqlite_overflow"))?,
                *page
                    .get(overflow_at + 2)
                    .ok_or_else(|| stage("enpass_sqlite_overflow"))?,
                *page
                    .get(overflow_at + 3)
                    .ok_or_else(|| stage("enpass_sqlite_overflow"))?,
            ]);
            let mut hops = 0;
            while payload.len() < payload_len {
                hops += 1;
                if hops > MAX_PAGES || next == 0 {
                    return Err(stage("enpass_sqlite_overflow"));
                }
                let site = if hops == 1 { "ovf_first" } else { "ovf_next" };
                let overflow = self.page(next, site)?;
                if overflow.len() < usable {
                    return Err(stage("enpass_sqlite_overflow"));
                }
                next = u32::from_be_bytes([overflow[0], overflow[1], overflow[2], overflow[3]]);
                let take = (payload_len - payload.len()).min(usable - 4);
                let chunk = overflow
                    .get(4..4 + take)
                    .ok_or_else(|| stage("enpass_sqlite_overflow"))?;
                payload.extend_from_slice(chunk);
            }
        }
        Ok(payload)
    }
}

pub(crate) struct Table {
    pub(crate) columns: Vec<String>,
    pub(crate) rows: Vec<Row>,
}

impl Table {
    pub(crate) fn col<'a>(&self, row: &'a Row, name: &str) -> Option<&'a SqlValue> {
        let index = self
            .columns
            .iter()
            .position(|column| column.eq_ignore_ascii_case(name))?;
        row.values.get(index)
    }
}

pub(crate) struct Row {
    pub(crate) values: Vec<SqlValue>,
}

fn parse_record(payload: &[u8]) -> Result<Row, Error> {
    let (header_len, n) = read_varint(payload, 0)?;
    let header_len = header_len as usize;
    if header_len > payload.len() || header_len < n {
        return Err(stage("enpass_sqlite_record"));
    }
    let mut serials = Vec::new();
    let mut cursor = n;
    while cursor < header_len {
        let (serial, used) = read_varint(payload, cursor)?;
        serials.push(serial);
        cursor += used;
    }
    let mut values = Vec::new();
    let mut body = header_len;
    for serial in serials {
        let (value, used) = read_serial(payload, body, serial)?;
        values.push(value);
        body += used;
    }
    Ok(Row { values })
}

fn read_serial(payload: &[u8], offset: usize, serial: u64) -> Result<(SqlValue, usize), Error> {
    match serial {
        0 => Ok((SqlValue::Null, 0)),
        1 => Ok((SqlValue::Int(read_int(payload, offset, 1)?), 1)),
        2 => Ok((SqlValue::Int(read_int(payload, offset, 2)?), 2)),
        3 => Ok((SqlValue::Int(read_int(payload, offset, 3)?), 3)),
        4 => Ok((SqlValue::Int(read_int(payload, offset, 4)?), 4)),
        5 => Ok((SqlValue::Int(read_int(payload, offset, 6)?), 6)),
        6 => Ok((SqlValue::Int(read_int(payload, offset, 8)?), 8)),
        7 => {
            let bytes = payload
                .get(offset..offset + 8)
                .ok_or_else(|| stage("enpass_sqlite_serial"))?;
            let mut arr = [0u8; 8];
            arr.copy_from_slice(bytes);
            Ok((SqlValue::Real(f64::from_be_bytes(arr)), 8))
        }
        8 => Ok((SqlValue::Int(0), 0)),
        9 => Ok((SqlValue::Int(1), 0)),
        n if n >= 12 && n % 2 == 0 => {
            let len = ((n - 12) / 2) as usize;
            let bytes = payload
                .get(offset..offset + len)
                .ok_or_else(|| stage("enpass_sqlite_serial"))?;
            Ok((SqlValue::Blob(bytes.to_vec()), len))
        }
        n if n >= 13 && n % 2 == 1 => {
            let len = ((n - 13) / 2) as usize;
            let bytes = payload
                .get(offset..offset + len)
                .ok_or_else(|| stage("enpass_sqlite_serial"))?;
            Ok((
                SqlValue::Text(String::from_utf8_lossy(bytes).into_owned()),
                len,
            ))
        }
        _ => Err(stage("enpass_sqlite_serial")),
    }
}

fn read_int(payload: &[u8], offset: usize, len: usize) -> Result<i64, Error> {
    let bytes = payload
        .get(offset..offset + len)
        .ok_or_else(|| stage("enpass_sqlite_serial"))?;
    let mut value = if bytes[0] & 0x80 != 0 { -1i64 } else { 0 };
    for byte in bytes {
        value = (value << 8) | i64::from(*byte);
    }
    Ok(value)
}

fn read_varint(bytes: &[u8], offset: usize) -> Result<(u64, usize), Error> {
    let mut value = 0u64;
    for i in 0..9 {
        let byte = *bytes
            .get(offset + i)
            .ok_or_else(|| stage("enpass_sqlite_varint"))?;
        if i == 8 {
            value = (value << 8) | u64::from(byte);
            return Ok((value, 9));
        }
        value = (value << 7) | u64::from(byte & 0x7f);
        if byte & 0x80 == 0 {
            return Ok((value, i + 1));
        }
    }
    Err(stage("enpass_sqlite_varint"))
}

fn local_payload_size(payload: usize, usable: usize) -> usize {
    let max_local = usable.saturating_sub(35);
    let min_local = ((usable.saturating_sub(12)) * 32 / 255).saturating_sub(23);
    if payload <= max_local {
        return payload;
    }
    let span = usable.saturating_sub(4).max(1);
    let surplus = min_local + (payload - min_local) % span;
    if surplus <= max_local {
        surplus
    } else {
        min_local
    }
}

fn parse_columns(sql: &str) -> Vec<String> {
    let sql = strip_sql_comments(sql);
    let Some(start) = sql.find('(') else {
        return Vec::new();
    };
    let Some(end) = sql.rfind(')') else {
        return Vec::new();
    };
    if end <= start {
        return Vec::new();
    }
    let mut columns = Vec::new();
    let mut current = String::new();
    let mut depth = 0;
    for ch in sql[start + 1..end].chars() {
        match ch {
            '(' => {
                depth += 1;
                current.push(ch);
            }
            ')' => {
                depth -= 1;
                current.push(ch);
            }
            ',' if depth == 0 => {
                if let Some(name) = column_name(&current) {
                    columns.push(name);
                }
                current.clear();
            }
            _ => current.push(ch),
        }
    }
    if let Some(name) = column_name(&current) {
        columns.push(name);
    }
    columns
}

fn column_name(piece: &str) -> Option<String> {
    let trimmed = piece.trim();
    if trimmed.is_empty() {
        return None;
    }
    let upper = trimmed.to_ascii_uppercase();
    if upper.starts_with("CONSTRAINT")
        || upper.starts_with("PRIMARY")
        || upper.starts_with("UNIQUE")
        || upper.starts_with("CHECK")
        || upper.starts_with("FOREIGN")
    {
        return None;
    }
    if let Some(quoted) = quoted_ident(trimmed) {
        return Some(quoted);
    }
    let name = trimmed
        .split_whitespace()
        .next()?
        .trim_matches(|c| c == '"' || c == '`' || c == '[' || c == ']');
    if name.is_empty() {
        None
    } else {
        Some(name.to_string())
    }
}

fn quoted_ident(piece: &str) -> Option<String> {
    let bytes = piece.as_bytes();
    let (open, close) = match bytes.first().copied()? {
        b'"' => (b'"', b'"'),
        b'`' => (b'`', b'`'),
        b'[' => (b'[', b']'),
        _ => return None,
    };
    let mut name = String::new();
    let mut chars = piece[1..].chars();
    while let Some(ch) = chars.next() {
        if ch as u32 == close as u32 {
            if close == b'"' && chars.clone().next() == Some('"') {
                chars.next();
                name.push('"');
                continue;
            }
            return Some(name);
        }
        let _ = open;
        name.push(ch);
    }
    None
}

fn strip_sql_comments(sql: &str) -> String {
    let mut out = String::with_capacity(sql.len());
    let chars: Vec<char> = sql.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        if chars[i] == '-' && chars.get(i + 1) == Some(&'-') {
            i += 2;
            while i < chars.len() && chars[i] != '\n' {
                i += 1;
            }
            continue;
        }
        if chars[i] == '/' && chars.get(i + 1) == Some(&'*') {
            i += 2;
            while i + 1 < chars.len() && !(chars[i] == '*' && chars[i + 1] == '/') {
                i += 1;
            }
            i = (i + 2).min(chars.len());
            out.push(' ');
            continue;
        }
        out.push(chars[i]);
        i += 1;
    }
    out
}

#[cfg(test)]
pub(crate) fn write_simple_db(
    page_size: usize,
    reserved: usize,
    tables: &[(&str, &str, Vec<Vec<SqlValue>>)],
) -> Vec<u8> {
    // Page 1 holds sqlite_master. Each user table gets the next pages as leaves.
    let mut pages: Vec<Vec<u8>> = vec![vec![0u8; page_size]];
    let mut master_rows = Vec::new();
    let mut next_root = 2u32;
    for (name, sql, rows) in tables {
        let root = next_root;
        let leaf_pages = encode_leaf_pages(page_size, reserved, rows, false);
        next_root += leaf_pages.len() as u32;
        pages.extend(leaf_pages);
        master_rows.push(vec![
            SqlValue::Text("table".into()),
            SqlValue::Text((*name).into()),
            SqlValue::Text((*name).into()),
            SqlValue::Int(root as i64),
            SqlValue::Text((*sql).into()),
        ]);
    }
    let master_page = encode_leaf_page(page_size, reserved, &master_rows, true);
    pages[0] = master_page;
    let mut file = Vec::new();
    for page in pages {
        file.extend_from_slice(&page);
    }
    file
}

#[cfg(test)]
fn encode_leaf_pages(
    page_size: usize,
    reserved: usize,
    rows: &[Vec<SqlValue>],
    page1: bool,
) -> Vec<Vec<u8>> {
    let _ = page1;
    vec![encode_leaf_page(page_size, reserved, rows, false)]
}

#[cfg(test)]
fn encode_leaf_page(
    page_size: usize,
    reserved: usize,
    rows: &[Vec<SqlValue>],
    page1: bool,
) -> Vec<u8> {
    let mut page = vec![0u8; page_size];
    let usable = page_size - reserved;
    if page1 {
        page[..16].copy_from_slice(SQLITE_MAGIC);
        let size = if page_size == 65536 {
            1u16
        } else {
            page_size as u16
        };
        page[16..18].copy_from_slice(&size.to_be_bytes());
        page[18] = 1;
        page[19] = 1;
        page[20] = reserved as u8;
        page[21] = 64;
        page[22] = 32;
        page[23] = 32;
        page[28..32].copy_from_slice(&1u32.to_be_bytes());
        page[44..48].copy_from_slice(&4u32.to_be_bytes());
        page[56..60].copy_from_slice(&1u32.to_be_bytes());
        page[60..64].copy_from_slice(&0u32.to_be_bytes());
    }
    let header = if page1 { 100 } else { 0 };
    page[header] = 0x0d;
    let mut content = usable;
    let mut pointers = Vec::new();
    for (rowid, values) in rows.iter().enumerate() {
        let payload = encode_record(values);
        let mut cell = Vec::new();
        write_varint(&mut cell, payload.len() as u64);
        write_varint(&mut cell, (rowid as u64) + 1);
        cell.extend_from_slice(&payload);
        content -= cell.len();
        page[content..content + cell.len()].copy_from_slice(&cell);
        pointers.push(content as u16);
    }
    page[header + 3..header + 5].copy_from_slice(&(pointers.len() as u16).to_be_bytes());
    page[header + 5..header + 7].copy_from_slice(&(content as u16).to_be_bytes());
    let mut ptr = header + 8;
    for pointer in pointers {
        page[ptr..ptr + 2].copy_from_slice(&pointer.to_be_bytes());
        ptr += 2;
    }
    page
}

#[cfg(test)]
fn encode_record(values: &[SqlValue]) -> Vec<u8> {
    let mut serials = Vec::new();
    let mut body = Vec::new();
    for value in values {
        match value {
            SqlValue::Null => write_varint(&mut serials, 0),
            SqlValue::Int(0) => write_varint(&mut serials, 8),
            SqlValue::Int(1) => write_varint(&mut serials, 9),
            SqlValue::Int(v) => {
                write_varint(&mut serials, 6);
                body.extend_from_slice(&v.to_be_bytes());
            }
            SqlValue::Real(v) => {
                write_varint(&mut serials, 7);
                body.extend_from_slice(&v.to_be_bytes());
            }
            SqlValue::Text(text) => {
                write_varint(&mut serials, 13 + (text.len() as u64) * 2);
                body.extend_from_slice(text.as_bytes());
            }
            SqlValue::Blob(blob) => {
                write_varint(&mut serials, 12 + (blob.len() as u64) * 2);
                body.extend_from_slice(blob);
            }
        }
    }
    let mut header_size = serials.len() + 1;
    loop {
        let mut encoded = Vec::new();
        write_varint(&mut encoded, header_size as u64);
        let actual = encoded.len() + serials.len();
        if actual == header_size {
            break;
        }
        header_size = actual;
    }
    let mut out = Vec::new();
    write_varint(&mut out, header_size as u64);
    out.extend_from_slice(&serials);
    out.extend_from_slice(&body);
    out
}

#[cfg(test)]
fn write_varint(out: &mut Vec<u8>, mut value: u64) {
    if value <= 0x7f {
        out.push(value as u8);
        return;
    }
    let mut bytes = [0u8; 9];
    let mut n = 0;
    while value > 0 {
        bytes[n] = (value & 0x7f) as u8;
        value >>= 7;
        n += 1;
    }
    for i in (1..n).rev() {
        out.push(bytes[i] | 0x80);
    }
    out.push(bytes[0]);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn roundtrip_simple_table() {
        let db = write_simple_db(
            1024,
            0,
            &[(
                "item",
                "CREATE TABLE item(uuid TEXT, title TEXT)",
                vec![vec![
                    SqlValue::Text("abc".into()),
                    SqlValue::Text("메일".into()),
                ]],
            )],
        );
        let opened = SqliteDb::open(&db).expect("open");
        let table = opened.table("item").expect("table");
        assert_eq!(table.rows.len(), 1);
        assert_eq!(
            table.col(&table.rows[0], "title").unwrap().as_text(),
            "메일"
        );
    }

    #[test]
    fn parses_quoted_names_comments_and_empty_tables() {
        let db = write_simple_db(
            1024,
            48,
            &[
                (
                    "item",
                    "CREATE TABLE \"item\" (\n  \"uuid\" TEXT, -- id\n  \"title\" TEXT /* label */\n)",
                    vec![],
                ),
                (
                    "itemfield",
                    "CREATE TABLE itemfield(item_uuid TEXT, type TEXT, value TEXT)",
                    vec![vec![
                        SqlValue::Text("abc".into()),
                        SqlValue::Text("username".into()),
                        SqlValue::Text("ada".into()),
                    ]],
                ),
            ],
        );
        let opened = SqliteDb::open(&db).expect("open");
        let items = opened.table("ITEM").expect("item");
        assert!(items.rows.is_empty());
        assert_eq!(items.columns, vec!["uuid".to_string(), "title".to_string()]);
        let fields = opened.table("itemfield").expect("fields");
        assert_eq!(fields.rows.len(), 1);
    }

    #[test]
    fn missing_table_reports_stage() {
        let db = write_simple_db(
            4096,
            80,
            &[(
                "item",
                "CREATE TABLE item(uuid TEXT)",
                vec![vec![SqlValue::Text("abc".into())]],
            )],
        );
        let opened = SqliteDb::open(&db).expect("open");
        assert_eq!(
            opened.table("itemfield").err(),
            Some(Error::InvalidInputStage("enpass_sqlite_missing_table"))
        );
    }

    #[test]
    fn skips_zero_rootpage_and_reports_page_geometry() {
        let mut db = write_simple_db(
            1024,
            48,
            &[(
                "item",
                "CREATE TABLE item(uuid TEXT)",
                vec![vec![SqlValue::Text("abc".into())]],
            )],
        );
        let opened = SqliteDb::open(&db).expect("open");
        assert_eq!(opened.table("item").unwrap().rows.len(), 1);

        let err = opened.page(0, "root").unwrap_err();
        match err {
            Error::InvalidInputDetail(detail) => {
                assert!(detail.starts_with("enpass_sqlite_page_oob:root:r=0:"));
                assert!(detail.contains(":t=2:"));
                assert!(detail.contains(":p=1024:"));
                assert!(detail.contains(":v=48"));
                assert!(!detail.contains("abc"));
            }
            other => panic!("unexpected {other}"),
        }
        let _ = &mut db;
    }
}
