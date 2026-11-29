use rusqlite::{Connection, OptionalExtension};

use crate::domain::{
    JournalIdentifier, JournalUsn, LibraryChangeId, LibraryRecoveryAuthority,
    LibraryRecoveryAuthorityReason, LibraryRecoveryOpeningBoundary, LibraryRootGeneration,
    ScanError,
};

use super::{database_error, sqlite_integer, sqlite_unsigned};

pub(super) fn load(
    connection: &Connection,
    change_id: LibraryChangeId,
) -> Result<Option<LibraryRecoveryAuthority>, ScanError> {
    let stored = connection
        .query_row(
            "SELECT authority.run_id, authority.root_id, authority.root_generation,
                    authority.reason, authority.opening_journal_id,
                    authority.opening_next_usn, authority.authorized_unix_ms,
                    authority.retired_unix_ms, baseline.volume_guid,
                    baseline.volume_serial, baseline.root_file_reference,
                    baseline.journal_id, baseline.opening_next_usn,
                    baseline.protocol_version, baseline.contract_version
             FROM library_recovery_authorities AS authority
             LEFT JOIN library_persistent_journal_baselines AS baseline
               ON baseline.change_id = authority.change_id
             WHERE authority.change_id = ?1",
            [sqlite_integer(
                change_id.value(),
                "recovery authority change id",
            )?],
            |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, i64>(2)?,
                    row.get::<_, String>(3)?,
                    row.get::<_, Option<String>>(4)?,
                    row.get::<_, Option<String>>(5)?,
                    row.get::<_, i64>(6)?,
                    row.get::<_, Option<i64>>(7)?,
                    row.get::<_, Option<String>>(8)?,
                    row.get::<_, Option<String>>(9)?,
                    row.get::<_, Option<Vec<u8>>>(10)?,
                    row.get::<_, Option<String>>(11)?,
                    row.get::<_, Option<String>>(12)?,
                    row.get::<_, Option<i64>>(13)?,
                    row.get::<_, Option<i64>>(14)?,
                ))
            },
        )
        .optional()
        .map_err(database_error)?;
    let Some((
        run_id,
        root_id,
        root_generation,
        reason,
        opening_journal_id,
        opening_next_usn,
        authorized_unix_ms,
        retired_unix_ms,
        volume_guid,
        volume_serial,
        root_file_reference,
        baseline_journal_id,
        baseline_opening_next_usn,
        protocol_version,
        contract_version,
    )) = stored
    else {
        return Ok(None);
    };
    let stored_opening_pair = match (opening_journal_id, opening_next_usn) {
        (Some(journal_id), Some(next_usn)) => {
            if JournalIdentifier::parse_canonical(&journal_id).is_err()
                || JournalUsn::parse_canonical(&next_usn).is_err()
            {
                return Err(ScanError::new(
                    "metadata_inventory_recovery_authority_corrupt",
                    "The retained recovery opening boundary is invalid",
                ));
            }
            Some((journal_id, next_usn))
        }
        (None, None) => None,
        _ => {
            return Err(ScanError::new(
                "metadata_inventory_recovery_authority_corrupt",
                "The recovery opening boundary is incomplete",
            ));
        }
    };
    let opening_boundary = match (
        volume_guid,
        volume_serial,
        root_file_reference,
        baseline_journal_id,
        baseline_opening_next_usn,
        protocol_version,
        contract_version,
    ) {
        (
            Some(volume_guid),
            Some(volume_serial),
            Some(root_file_reference),
            Some(journal_id),
            Some(next_usn),
            Some(protocol_version),
            Some(contract_version),
        ) => {
            if stored_opening_pair
                .as_ref()
                .is_some_and(|stored| stored.0 != journal_id || stored.1 != next_usn)
            {
                return Err(ScanError::new(
                    "metadata_inventory_recovery_authority_corrupt",
                    "The recovery opening boundary disagrees with its journal window",
                ));
            }
            Some(LibraryRecoveryOpeningBoundary {
                volume: crate::domain::PersistentJournalVolumeIdentity {
                    volume_guid,
                    volume_serial: volume_serial.parse().map_err(|_| {
                        ScanError::new(
                            "metadata_inventory_recovery_authority_corrupt",
                            "The recovery opening volume serial is invalid",
                        )
                    })?,
                },
                root_file_reference: crate::domain::JournalFileReference::from_bytes(
                    &root_file_reference,
                )
                .map_err(|_| {
                    ScanError::new(
                        "metadata_inventory_recovery_authority_corrupt",
                        "The recovery opening root identity is invalid",
                    )
                })?,
                journal_id: JournalIdentifier::parse_canonical(&journal_id).map_err(|_| {
                    ScanError::new(
                        "metadata_inventory_recovery_authority_corrupt",
                        "The recovery opening journal identifier is invalid",
                    )
                })?,
                next_usn: JournalUsn::parse_canonical(&next_usn).map_err(|_| {
                    ScanError::new(
                        "metadata_inventory_recovery_authority_corrupt",
                        "The recovery opening journal boundary is invalid",
                    )
                })?,
                protocol_version: u16::try_from(protocol_version).map_err(|_| {
                    ScanError::new(
                        "metadata_inventory_recovery_authority_corrupt",
                        "The recovery opening protocol version is invalid",
                    )
                })?,
                contract_version: u16::try_from(contract_version).map_err(|_| {
                    ScanError::new(
                        "metadata_inventory_recovery_authority_corrupt",
                        "The recovery opening contract version is invalid",
                    )
                })?,
            })
        }
        (None, None, None, None, None, None, None) => None,
        _ => {
            return Err(ScanError::new(
                "metadata_inventory_recovery_authority_corrupt",
                "The recovery opening journal identity is incomplete",
            ));
        }
    };
    let authority = LibraryRecoveryAuthority {
        change_id,
        run_id,
        root_id,
        root_generation: LibraryRootGeneration::new(sqlite_unsigned(
            root_generation,
            "recovery authority root generation",
        )?)
        .ok_or_else(|| {
            ScanError::new(
                "metadata_inventory_recovery_authority_corrupt",
                "The recovery root generation is invalid",
            )
        })?,
        reason: parse_recovery_authority_reason(&reason)?,
        opening_boundary,
        authorized_unix_ms,
        retired_unix_ms,
    };
    validate_fields(&authority)?;
    // Retired history outlives the baseline window that supplied execution identity.
    if authority.retired_unix_ms.is_none() {
        require_opening_boundary(&authority)?;
    }
    Ok(Some(authority))
}

fn validate_fields(authority: &LibraryRecoveryAuthority) -> Result<(), ScanError> {
    if authority.run_id.is_empty()
        || authority.run_id.len() > 512
        || authority.root_id.is_empty()
        || authority.root_id.len() > 512
        || authority
            .retired_unix_ms
            .is_some_and(|retired| retired < authority.authorized_unix_ms)
    {
        return Err(ScanError::new(
            "metadata_inventory_recovery_authority_invalid",
            "The metadata recovery authority is invalid",
        ));
    }
    if let Some(boundary) = &authority.opening_boundary {
        boundary.validate()?;
    }
    Ok(())
}

pub(super) fn validate_authorization(
    authority: &LibraryRecoveryAuthority,
) -> Result<(), ScanError> {
    validate_fields(authority)?;
    require_opening_boundary(authority)
}

fn require_opening_boundary(authority: &LibraryRecoveryAuthority) -> Result<(), ScanError> {
    if authority.reason.requires_opening_boundary() && authority.opening_boundary.is_none() {
        return Err(ScanError::new(
            "metadata_inventory_recovery_authority_invalid",
            "The metadata recovery authority is invalid",
        ));
    }
    Ok(())
}

fn parse_recovery_authority_reason(
    value: &str,
) -> Result<LibraryRecoveryAuthorityReason, ScanError> {
    match value {
        "existing_root_baseline" => Ok(LibraryRecoveryAuthorityReason::ExistingRootBaseline),
        "first_import_boundary" => Ok(LibraryRecoveryAuthorityReason::FirstImportBoundary),
        "journal_gap" => Ok(LibraryRecoveryAuthorityReason::JournalGap),
        "journal_reset" => Ok(LibraryRecoveryAuthorityReason::JournalReset),
        "journal_trim" => Ok(LibraryRecoveryAuthorityReason::JournalTrim),
        "journal_reconstruction_failure" => {
            Ok(LibraryRecoveryAuthorityReason::JournalReconstructionFailure)
        }
        "containment_failure" => Ok(LibraryRecoveryAuthorityReason::ContainmentFailure),
        "broker_after_current_failure" => {
            Ok(LibraryRecoveryAuthorityReason::BrokerAfterCurrentFailure)
        }
        "watcher_uncovered_gap" => Ok(LibraryRecoveryAuthorityReason::WatcherUncoveredGap),
        _ => Err(ScanError::new(
            "metadata_inventory_recovery_authority_corrupt",
            "The metadata recovery reason is invalid",
        )),
    }
}
