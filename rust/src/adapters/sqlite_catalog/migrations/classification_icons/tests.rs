use super::*;

use crate::adapters::sqlite_catalog::classification::tests::{predict, setup};
use crate::adapters::sqlite_catalog::organization::tests::{fixture, publish};
use crate::ports::organization::OrganizationRepository;

pub(in crate::adapters::sqlite_catalog) fn restore_legacy_icon_schema(connection: &Connection) {
    super::super::template_exports::legacy(connection);
    connection
        .execute_batch(
            "DROP TABLE classification_category_icons;
         ALTER TABLE organization_album_icons RENAME TO expanded_album_icons;",
        )
        .unwrap();
    connection
        .execute_batch(super::super::album_icons::LEGACY_ICONS)
        .unwrap();
    connection
        .execute_batch(
            "INSERT INTO organization_album_icons SELECT album_id, icon FROM expanded_album_icons;
         DROP TABLE expanded_album_icons;",
        )
        .unwrap();
}

#[test]
fn icon_upgrade_is_atomic_preserves_existing_choices_and_predictions_and_is_idempotent() {
    let (_directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    let run = setup(&mut catalog);
    predict(&mut catalog, &run, "a", "existing", "drawing");
    let created = catalog
        .create_organization_album("album", 0, "Saved", OrganizationAlbumIcon::Nature)
        .unwrap();
    let history = catalog.load_organization_history().unwrap();
    let connection = &mut catalog.connection;
    let prediction: (i64, String) = connection
        .query_row(
            "SELECT publication_id, payload FROM classification_predictions",
            [],
            |row| Ok((row.get(0)?, row.get(1)?)),
        )
        .unwrap();
    let display: (i64, String, i64) = connection.query_row(
        "SELECT publication_id, category_id, generation FROM classification_display_predictions",
        [], |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
    ).unwrap();
    let revision: i64 = connection
        .query_row("SELECT revision FROM catalog_state", [], |row| row.get(0))
        .unwrap();
    restore_legacy_icon_schema(connection);
    connection
        .execute_batch(
            "UPDATE schema_info SET version = 85; PRAGMA user_version = 85;
         CREATE TEMP TRIGGER reject_icons_upgrade BEFORE UPDATE ON schema_info
         BEGIN SELECT RAISE(ABORT, 'injected migration failure'); END;",
        )
        .unwrap();
    assert!(upgrade(connection).is_err());
    super::super::album_icons::validate_legacy(connection).unwrap();
    assert_eq!(
        connection
            .query_row("PRAGMA user_version", [], |row| row.get::<_, i64>(0))
            .unwrap(),
        85
    );
    assert!(!connection.query_row(
        "SELECT EXISTS(SELECT 1 FROM sqlite_schema WHERE name = 'classification_category_icons')",
        [], |row| row.get::<_, bool>(0),
    ).unwrap());
    connection
        .execute_batch("DROP TRIGGER reject_icons_upgrade")
        .unwrap();
    for _ in 0..2 {
        upgrade(connection).unwrap();
        assert_eq!(
            connection
                .query_row("PRAGMA user_version", [], |row| row.get::<_, i64>(0))
                .unwrap(),
            86
        );
        assert_eq!(
            connection
                .query_row("SELECT revision FROM catalog_state", [], |row| row
                    .get::<_, i64>(0))
                .unwrap(),
            revision
        );
        assert_eq!(
            connection
                .query_row(
                    "SELECT publication_id, payload FROM classification_predictions",
                    [],
                    |row| Ok((row.get::<_, i64>(0)?, row.get::<_, String>(1)?)),
                )
                .unwrap(),
            prediction
        );
        assert_eq!(connection.query_row(
            "SELECT publication_id, category_id, generation FROM classification_display_predictions",
            [], |row| Ok((row.get::<_, i64>(0)?, row.get::<_, String>(1)?, row.get::<_, i64>(2)?)),
        ).unwrap(), display);
    }
    assert_eq!(
        catalog
            .find_organization_album(&created.album_id)
            .unwrap()
            .unwrap()
            .icon,
        OrganizationAlbumIcon::Nature
    );
    assert_eq!(catalog.load_organization_history().unwrap(), history);
    catalog
        .change_organization_album_icon(&created.album_id, OrganizationAlbumIcon::Camera)
        .unwrap();
    catalog.connection.execute(
        "INSERT INTO classification_category_icons(category_id, icon) VALUES ('drawing', 'camera')", [],
    ).unwrap();
    upgrade(&mut catalog.connection).unwrap();
    assert_eq!(
        catalog
            .connection
            .query_row(
                "SELECT icon FROM classification_category_icons WHERE category_id = 'drawing'",
                [],
                |row| row.get::<_, String>(0),
            )
            .unwrap(),
        "camera"
    );
    assert!(
        catalog
            .connection
            .execute(
                "UPDATE classification_category_icons SET icon = 'unsupported'",
                [],
            )
            .is_err()
    );
    catalog
        .connection
        .execute_batch(
            "PRAGMA ignore_check_constraints = ON;
         UPDATE classification_category_icons SET icon = 'unsupported';
         PRAGMA ignore_check_constraints = OFF;",
        )
        .unwrap();
    assert_eq!(
        validate_rows(&catalog.connection).unwrap_err().code,
        "classification_icons_invalid"
    );
}

#[test]
fn icon_upgrade_rejects_inconsistent_markers_and_malformed_previous_schema() {
    let (_directory, mut catalog) = fixture();
    let connection = &mut catalog.connection;
    restore_legacy_icon_schema(connection);
    connection
        .execute_batch("UPDATE schema_info SET version = 85; PRAGMA user_version = 84;")
        .unwrap();
    assert!(upgrade(connection).is_err());
    connection
        .execute_batch("PRAGMA user_version = 85; DROP TABLE organization_album_icons;")
        .unwrap();
    assert!(upgrade(connection).is_err());
    assert_eq!(
        connection
            .query_row("SELECT version FROM schema_info", [], |row| row
                .get::<_, i64>(0))
            .unwrap(),
        85
    );
    assert!(!connection.query_row(
        "SELECT EXISTS(SELECT 1 FROM sqlite_schema WHERE name = 'classification_category_icons')",
        [], |row| row.get::<_, bool>(0),
    ).unwrap());
}
