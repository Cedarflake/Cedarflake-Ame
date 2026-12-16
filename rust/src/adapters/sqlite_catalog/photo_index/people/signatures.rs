use super::{database_error, invalid};
use crate::domain::ScanError;
use crate::domain::photo_people::{Reference, normalized};
use rusqlite::{Connection, params};

const LIMIT: i64 = 256;

// Each disjoint band encodes eight signs. At lookup also probe the two
// nearest one-bit neighbors, since signs near zero are unstable.
fn signatures(features: &[f32], probe: bool) -> Vec<u16> {
    let mut output = Vec::with_capacity(if probe { 48 } else { 16 });
    for (index, band) in features.chunks_exact(8).enumerate() {
        let code = band
            .iter()
            .enumerate()
            .fold((index as u16) << 8, |key, (bit, &v)| {
                key | (u16::from(v >= 0.) << bit)
            });
        output.push(code);
        if probe {
            let mut positions = [0, 1, 2, 3, 4, 5, 6, 7];
            positions.sort_unstable_by(|&a, &b| band[a].abs().total_cmp(&band[b].abs()));
            for bit in &positions[..2] {
                output.push(code ^ (1 << bit));
            }
        }
    }
    output
}

pub(super) fn create(db: &Connection, features: &[f32]) -> Result<i64, ScanError> {
    let bytes: Vec<u8> = features.iter().flat_map(|v| v.to_le_bytes()).collect();
    db.execute(
        "INSERT INTO people_groups(pipeline,prototype) VALUES (?1,?2)",
        params![super::KIND.pipeline(), bytes],
    )
    .map_err(database_error)?;
    let id = db.last_insert_rowid();
    let mut insert = db
        .prepare_cached("INSERT INTO people_bands(person_id,code) VALUES(?1,?2)")
        .map_err(database_error)?;
    for code in signatures(features, false) {
        insert.execute(params![id, code]).map_err(database_error)?;
    }
    Ok(id)
}

pub(super) fn candidates(db: &Connection, features: &[f32]) -> Result<Vec<Reference>, ScanError> {
    if !normalized(features) {
        return Err(invalid());
    }
    let large: bool = db
        .query_row(
            "SELECT EXISTS(SELECT 1 FROM people_groups LIMIT 1 OFFSET ?1)",
            [LIMIT],
            |r| r.get(0),
        )
        .map_err(database_error)?;
    let (from, ordering) = if large {
        (
            "people_bands b JOIN people_groups g ON g.id=b.person_id WHERE b.code IN (SELECT value FROM json_each(?3)) AND",
            "GROUP BY g.id ORDER BY COUNT(*) DESC, g.id",
        )
    } else {
        ("people_groups g WHERE", "ORDER BY g.id")
    };
    let mut query = db
        .prepare_cached(&format!(
            "SELECT g.id,g.prototype FROM {from} g.pipeline=?1 AND EXISTS (
           SELECT 1 FROM people_members m
           JOIN photo_observations p ON p.id=m.observation_id
           JOIN asset_locations a ON a.location_id=p.location_id AND a.asset_id=p.asset_id
              AND a.source_generation=p.source_generation
           JOIN library_roots r ON r.active_scan_id=a.scan_id AND r.id=a.root_id
           WHERE m.person_id=g.id AND p.pipeline=g.pipeline AND p.kind='people'
        ) {ordering} LIMIT ?2"
        ))
        .map_err(database_error)?;
    query
        .raw_bind_parameter(1, super::KIND.pipeline())
        .map_err(database_error)?;
    query.raw_bind_parameter(2, LIMIT).map_err(database_error)?;
    if large {
        let probes = serde_json::to_string(&signatures(features, true)).map_err(|_| invalid())?;
        query
            .raw_bind_parameter(3, probes)
            .map_err(database_error)?;
    }
    let mut rows = query.raw_query();
    let mut references = Vec::new();
    while let Some(row) = rows.next().map_err(database_error)? {
        let bytes: Vec<u8> = row.get(1).map_err(database_error)?;
        let values: Vec<f32> = bytes
            .chunks_exact(4)
            .map(|b| f32::from_le_bytes([b[0], b[1], b[2], b[3]]))
            .collect();
        if bytes.len() != 512 || !normalized(&values) {
            return Err(invalid());
        }
        references.push(Reference {
            id: super::sqlite_unsigned(row.get(0).map_err(database_error)?, "person")?,
            features: values,
        });
    }
    Ok(references)
}
