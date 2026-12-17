use img_parts::{Bytes, png::PngChunk};

use crate::domain::media_metadata::PhotoMetadataEdit;

use super::{EditResult, fields, invalid, unsupported};

pub(super) const SIGNATURE: &[u8] = b"\x89PNG\r\n\x1A\n";

pub(super) fn edit(data: Bytes, edit: &PhotoMetadataEdit) -> EditResult<Vec<Bytes>> {
    let mut stream = data.slice(SIGNATURE.len()..);
    let mut parts = Vec::new();
    let mut has_pixels = false;
    let mut raw = None;
    for index in 0..16384 {
        let part = PngChunk::from_bytes(&mut stream).map_err(|_| invalid())?;
        let key = part.kind();
        if (index == 0) != (key == *b"IHDR") {
            return Err(invalid());
        }
        match &key {
            b"IHDR" => {
                let body = part.contents();
                if body.len() != 13 || body[..4] == [0; 4] || body[4..8] == [0; 4] {
                    return Err(invalid());
                }
            }
            b"acTL" | b"fcTL" | b"fdAT" => return Err(unsupported()),
            b"eXIf" => {
                if raw.replace(part.contents().clone()).is_some() {
                    return Err(invalid());
                }
                continue;
            }
            b"IDAT" => has_pixels |= !part.contents().is_empty(),
            b"IEND" => {
                if !has_pixels || !stream.is_empty() || !part.contents().is_empty() {
                    return Err(invalid());
                }
                if let Some(updated) = fields::rewrite(raw, edit)? {
                    parts.insert(1, PngChunk::new(*b"eXIf", updated));
                }
                parts.push(part);
                let mut output = vec![Bytes::from_static(SIGNATURE)];
                for chunk in parts {
                    output.extend(chunk.encoder());
                }
                return Ok(output);
            }
            b"PLTE" | b"tRNS" | b"cHRM" | b"gAMA" | b"iCCP" | b"sRGB" | b"sBIT" | b"bKGD"
            | b"cICP" | b"mDCV" | b"cLLI" => {}
            _ if key[0].is_ascii_uppercase() => return Err(unsupported()),
            _ if edit.strip_private => continue,
            _ => {}
        }
        parts.push(part);
    }
    Err(unsupported())
}
