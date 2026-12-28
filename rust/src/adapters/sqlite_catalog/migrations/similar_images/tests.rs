use crate::adapters::sqlite_catalog::organization::tests::fixture;

use super::*;

#[test]
fn similarity_content_requires_dispatch_without_claiming_unrelated_tables() {
    let (_directory, catalog) = fixture();
    catalog
        .connection
        .execute_batch(
            "PRAGMA foreign_keys = OFF;
         CREATE TABLE unrelated_parent(id INTEGER PRIMARY KEY);
         CREATE TABLE unrelated_child(parent_id INTEGER REFERENCES unrelated_parent(id));
         INSERT INTO unrelated_child VALUES (1);",
        )
        .unwrap();
    validate_content_rows(&catalog.connection).unwrap();

    catalog
        .connection
        .execute_batch("DELETE FROM similarity_dispatch")
        .unwrap();
    assert_eq!(
        validate_content_rows(&catalog.connection).unwrap_err().code,
        "catalog_similarity_contract_invalid"
    );
}
