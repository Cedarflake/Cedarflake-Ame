use rusqlite::Connection;

use crate::domain::ScanError;
use crate::domain::organization::OrganizationAlbumIcon;

use super::{database_error, schema_shape};

pub(super) const LEGACY_ICONS: &str = "CREATE TABLE organization_album_icons (
    album_id TEXT PRIMARY KEY NOT NULL REFERENCES organization_albums(album_id) ON DELETE CASCADE,
    icon TEXT NOT NULL CHECK(icon IN ('album', 'travel', 'nature', 'pets', 'people', 'food',
        'art', 'work', 'study', 'games', 'music', 'memories'))
)";

pub(super) const ICON_CHOICES: &str = "'album', 'travel', 'nature', 'pets', 'people', 'food',
     'art', 'work', 'study', 'games', 'music', 'memories',
     'camera', 'book', 'mood', 'screenshot', 'code', 'chat', 'landscape', 'beach',
     'flowers', 'city', 'home', 'car', 'sports', 'shopping', 'documents', 'map',
     'star', 'heart'";

fn schema() -> String {
    format!(
        "CREATE TABLE organization_album_icons (
            album_id TEXT PRIMARY KEY NOT NULL REFERENCES organization_albums(album_id)
                ON DELETE CASCADE,
            icon TEXT NOT NULL CHECK(icon IN ({ICON_CHOICES}))
        )"
    )
}

pub(super) fn expand_choices(connection: &Connection) -> Result<(), ScanError> {
    validate_legacy(connection)?;
    connection
        .execute_batch("ALTER TABLE organization_album_icons RENAME TO previous_album_icons;")
        .map_err(database_error)?;
    connection
        .execute_batch(&schema())
        .map_err(database_error)?;
    connection
        .execute_batch(
            "INSERT INTO organization_album_icons SELECT album_id, icon FROM previous_album_icons;
             DROP TABLE previous_album_icons;",
        )
        .map_err(database_error)
}

pub(super) fn validate(connection: &Connection) -> Result<(), ScanError> {
    validate_shape(connection, &schema())
}

pub(super) fn validate_legacy(connection: &Connection) -> Result<(), ScanError> {
    validate_shape(connection, LEGACY_ICONS)
}

fn validate_shape(connection: &Connection, sql: &str) -> Result<(), ScanError> {
    if !schema_shape::schema_object_sql_matches(
        connection,
        "table",
        "organization_album_icons",
        sql,
    )? {
        return Err(invalid());
    }
    Ok(())
}

pub(super) fn validate_rows(connection: &Connection) -> Result<(), ScanError> {
    let orphaned: bool = connection
        .query_row(
            "SELECT EXISTS(SELECT 1 FROM pragma_foreign_key_check('organization_album_icons'))",
            [],
            |row| row.get(0),
        )
        .map_err(database_error)?;
    if orphaned {
        return Err(invalid());
    }
    let mut statement = connection
        .prepare("SELECT DISTINCT icon FROM organization_album_icons")
        .map_err(database_error)?;
    let rows = statement
        .query_map([], |row| row.get::<_, String>(0))
        .map_err(database_error)?;
    for row in rows {
        if OrganizationAlbumIcon::from_stored(&row.map_err(database_error)?).is_none() {
            return Err(invalid());
        }
    }
    Ok(())
}

fn invalid() -> ScanError {
    ScanError::new(
        "catalog_album_icon_invalid",
        "Album icons require valid album ownership",
    )
}
