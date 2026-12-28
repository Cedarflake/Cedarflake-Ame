use std::sync::Arc;
use std::sync::atomic::{AtomicU64, Ordering};

use super::*;

fn validation_steps(catalog: &SqliteCatalog) -> u64 {
    let count = Arc::new(AtomicU64::new(0));
    let observed = Arc::clone(&count);
    catalog
        .connection
        .progress_handler(
            1,
            Some(move || {
                observed.fetch_add(1, Ordering::Relaxed);
                false
            }),
        )
        .unwrap();
    super::super::validation::catalog(&catalog.connection).unwrap();
    catalog
        .connection
        .progress_handler(0, None::<fn() -> bool>)
        .unwrap();
    count.load(Ordering::Relaxed)
}

#[test]
fn prediction_history_validation_bounds_repeated_taxonomy_work() {
    let (_directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    let run = setup(&mut catalog);
    predict(&mut catalog, &run, "a", "first", "drawing");
    let baseline = validation_steps(&catalog);
    for index in 0..64 {
        predict(
            &mut catalog,
            &run,
            "a",
            &format!("history-{index}"),
            "drawing",
        );
    }
    let grown = validation_steps(&catalog);
    assert!(
        grown - baseline < 64 * 60,
        "baseline={baseline}, grown={grown}"
    );
}

#[test]
fn reused_run_context_preserves_every_prediction_check() {
    for mutation in [
        "UPDATE classification_predictions SET payload = json_set(payload, '$.id', 'wrong') WHERE prediction_id = 'second'",
        "UPDATE classification_predictions SET digest = replace(digest, 'a', 'b') WHERE prediction_id = 'second'",
        "UPDATE classification_predictions SET payload = json_remove(payload, '$.initial.categories[1]') WHERE prediction_id = 'second'",
    ] {
        let (_directory, mut catalog) = fixture();
        publish(&mut catalog, "a", 'a');
        let run = setup(&mut catalog);
        predict(&mut catalog, &run, "a", "first", "drawing");
        predict(&mut catalog, &run, "a", "second", "drawing");
        catalog.connection.execute(mutation, []).unwrap();
        assert_eq!(
            super::super::validation::catalog(&catalog.connection)
                .unwrap_err()
                .code,
            "classification_record_invalid",
            "{mutation}",
        );
    }
}

#[test]
fn validation_handles_interleaved_runs_without_cross_run_reuse() {
    let (_directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    let first = setup(&mut catalog);
    predict(&mut catalog, &first, "a", "first-prediction", "drawing");
    predict(&mut catalog, &first, "a", "third-prediction", "drawing");
    let second =
        ClassificationRun::new(id("second-run"), first.model(), first.primary_rules(), None)
            .unwrap();
    catalog.begin_classification_run(&second, None).unwrap();
    predict(&mut catalog, &second, "a", "second-prediction", "photo");
    catalog.connection.execute(
        "UPDATE classification_predictions SET publication_id = 100 WHERE prediction_id = 'third-prediction'",
        [],
    ).unwrap();
    super::super::validation::catalog(&catalog.connection).unwrap();
}

#[test]
fn long_histories_require_each_batch_the_tail_and_the_next_run_to_validate() {
    let (_directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    let first = setup(&mut catalog);
    predict(&mut catalog, &first, "a", "first", "drawing");
    catalog.connection.execute_batch(
        "WITH RECURSIVE history(n) AS (
           SELECT 1 UNION ALL SELECT n + 1 FROM history WHERE n < 1409
         )
         INSERT INTO classification_predictions(
           prediction_id, run_id, configuration_revision, fingerprint_scheme, digest, byte_length, payload
         )
         SELECT 'entry-' || n, run_id, configuration_revision, fingerprint_scheme, digest, byte_length,
                json_set(payload, '$.id', 'entry-' || n)
         FROM history CROSS JOIN classification_predictions WHERE prediction_id = 'first'",
    ).unwrap();
    let next = ClassificationRun::new(id("second-run"), first.model(), first.primary_rules(), None)
        .unwrap();
    catalog.begin_classification_run(&next, None).unwrap();
    predict(&mut catalog, &next, "a", "next", "photo");
    super::super::validation::catalog(&catalog.connection).unwrap();

    for target in ["entry-513", "entry-899", "entry-1409", "next"] {
        let transaction = catalog.connection.transaction().unwrap();
        let changed = transaction.execute(
            "UPDATE classification_predictions SET payload = json_set(payload, '$.run_id', 'wrong')
             WHERE prediction_id = ?1",
            [target],
        ).unwrap();
        assert_eq!(changed, 1);
        let error = super::super::validation::catalog(&transaction).unwrap_err();
        assert_eq!(error.code, "classification_record_invalid", "{target}");
        transaction.rollback().unwrap();
    }
}
