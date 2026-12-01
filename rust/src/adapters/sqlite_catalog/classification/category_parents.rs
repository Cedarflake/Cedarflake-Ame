use std::collections::BTreeMap;

use rusqlite::Connection;

use crate::domain::ScanError;
use crate::domain::classification::CategoryId;

use super::super::database_error;
use super::codec;

// Active rule membership bounds this relation to the current taxonomy. Origin identity survives
// edits; inheritance additionally requires both admitted meanings to remain current.
pub(in crate::adapters::sqlite_catalog) const QUERY: &str =
    "SELECT child.category_id, parent.category_id AS parent_category_id
     FROM classification_state AS state
     JOIN classification_rule_members AS child ON child.rules_revision = state.active_rules
     JOIN classification_managed_categories AS origin ON origin.category_id = child.category_id
       AND origin.admitted_semantic_revision = child.semantic_revision
     JOIN classification_rule_members AS parent ON parent.rules_revision = state.active_rules
       AND parent.category_id = origin.purpose_category_id
     JOIN classification_maintenance_evidence AS evidence ON evidence.operation_id = origin.operation_id
     WHERE state.singleton = 1 AND child.category_id != parent.category_id
       AND json_extract(evidence.payload, '$.version') = 1
       AND json_extract(evidence.payload, '$.naming.kind') = 'purpose'
       AND json_extract(evidence.payload, '$.naming.category') = parent.category_id
       AND json_extract(evidence.payload, '$.naming.category_revision') = parent.semantic_revision
       AND EXISTS (
         SELECT 1 FROM json_each(evidence.payload, '$.candidates') AS candidate
         WHERE json_extract(candidate.value, '$.category') = child.category_id
           AND json_extract(candidate.value, '$.concept') = origin.concept_id
       )";

pub(in crate::adapters::sqlite_catalog) fn load(
    connection: &Connection,
) -> Result<BTreeMap<CategoryId, CategoryId>, ScanError> {
    let mut statement = connection.prepare(QUERY).map_err(database_error)?;
    let rows = statement
        .query_map([], |row| {
            Ok((row.get::<_, String>(0)?, row.get::<_, String>(1)?))
        })
        .map_err(database_error)?;
    let mut parents = BTreeMap::new();
    for row in rows {
        let (child, parent) = row.map_err(database_error)?;
        parents.insert(codec::category_id(child)?, codec::category_id(parent)?);
    }
    Ok(parents)
}
