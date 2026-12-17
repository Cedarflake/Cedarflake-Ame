use super::{
    CRATE_PARENT_MODULE_CONTRACTS, LOCAL_MODULE_CONTRACTS,
    assert_availability_exact_source_contract_with_environment,
};

const LOCAL_SOURCE: &str = include_str!("../../local_files.rs");
const DOMAIN_SOURCE: &str = include_str!("../../../domain/mod.rs");
const METADATA_SOURCE: &str = include_str!("../../../domain/library_metadata_inventory.rs");
const ADAPTERS_SOURCE: &str = include_str!("../../mod.rs");
const CRATE_SOURCE: &str = include_str!("../../../lib.rs");

pub(super) fn is_gallery_rule_derive(source: &str, item: &syn::Item, path: &syn::Path) -> bool {
    let syn::Item::Enum(definition) = item else {
        return false;
    };
    source == "domain"
        && matches!(
            definition.ident.to_string().as_str(),
            "GallerySortKey"
                | "GallerySortDirection"
                | "GalleryDuplicateMode"
                | "GalleryCollection"
        )
        && matches!(
            super::normalized_tokens(path).as_str(),
            "serde :: Serialize" | "serde :: Deserialize"
        )
}

#[test]
fn root_availability_allows_unrelated_sibling_modules_without_alternate_loaders() {
    for parent in ["domain", "adapters-parent"] {
        let source = syn::parse_file(
            "pub mod future_feature; mod private_feature;
             #[cfg(windows)] pub(crate) mod platform_feature;",
        )
        .unwrap();
        let mut errors = Vec::new();
        super::validate_availability_module_topology(parent, &source, &[], &mut errors);
        assert!(errors.is_empty(), "{parent}: {errors:?}");

        for source in [
            "pub mod future_feature; pub mod future_feature;",
            "#[path = \"alternate.rs\"] pub mod future_feature;",
            "#[cfg_attr(test, path = \"alternate.rs\")] pub mod future_feature;",
            "#[adversarial_loader] pub mod future_feature;",
            "pub mod future_feature { include!(\"alternate.rs\"); }",
            "#[derive(serde::Serialize)] enum Other { Item }",
            "#[derive(custom::Serialize)] enum GalleryCollection { Item }",
        ] {
            let source = syn::parse_file(source).unwrap();
            let mut errors = Vec::new();
            super::validate_availability_module_topology(parent, &source, &[], &mut errors);
            assert!(!errors.is_empty(), "{parent}");
        }
    }
}

#[test]
fn root_availability_admitted_modules_preserve_exact_source_loading_contracts() {
    for module_name in [
        "catalog_identity",
        "directory_coverage",
        "directory_enumeration",
        "media_signature",
        "metadata_inventory_evidence",
        "file_admission",
        "file_revalidation",
        "preview_cache_namespace",
        "preview_source",
        "scan_enumeration",
    ] {
        let contracts = LOCAL_MODULE_CONTRACTS
            .iter()
            .filter(|contract| contract.name == module_name)
            .collect::<Vec<_>>();
        assert_eq!(contracts.len(), 1);
        assert_eq!(contracts[0].visibility, "");
        assert!(contracts[0].attributes.is_empty());
        assert!(!contracts[0].is_inline);
    }
    let observation = LOCAL_MODULE_CONTRACTS
        .iter()
        .filter(|contract| contract.name == "source_content_observation")
        .collect::<Vec<_>>();
    assert_eq!(observation.len(), 1);
    assert_eq!(observation[0].visibility, "");
    assert_eq!(observation[0].attributes, ["cfg(all(windows,test))"]);
    assert!(!observation[0].is_inline);
    for module_name in [
        "root_location",
        "identity_lookup",
        "relocated_file",
        "viewer_directory",
    ] {
        let contracts = LOCAL_MODULE_CONTRACTS
            .iter()
            .filter(|contract| contract.name == module_name)
            .collect::<Vec<_>>();
        assert_eq!(contracts.len(), 1, "{module_name}");
        assert_eq!(contracts[0].visibility, "", "{module_name}");
        assert_eq!(contracts[0].attributes, ["cfg(windows)"], "{module_name}");
        assert!(!contracts[0].is_inline, "{module_name}");
    }
    let fixtures = CRATE_PARENT_MODULE_CONTRACTS
        .iter()
        .filter(|contract| contract.name == "media_fixtures")
        .collect::<Vec<_>>();
    assert_eq!(fixtures.len(), 1);
    assert_eq!(fixtures[0].visibility, "pub(crate)");
    assert_eq!(
        fixtures[0].attributes,
        ["cfg(test)", "path=\"../test_support/media_fixtures.rs\""]
    );
    assert!(!fixtures[0].is_inline);
    assert_contract(LOCAL_SOURCE, CRATE_SOURCE)
        .expect("the complete live source contract must accept the exact declarations");
}

#[test]
fn root_availability_admitted_modules_reject_alternate_generated_or_broader_loading() {
    let local_source = LOCAL_SOURCE.replace("\r\n", "\n");
    let crate_source = CRATE_SOURCE.replace("\r\n", "\n");
    let signature = "mod media_signature;";
    let observation = concat!(
        "#[cfg(all(windows, test))]\n",
        "mod source_content_observation;"
    );
    let fixtures = concat!(
        "#[cfg(test)]\n",
        "#[path = \"../test_support/media_fixtures.rs\"]\n",
        "pub(crate) mod media_fixtures;"
    );
    for (source, declaration, replacements, source_key, module_name) in [
        (
            LOCAL_SOURCE,
            "mod directory_enumeration;",
            vec![
                "".to_owned(),
                "pub mod directory_enumeration;".to_owned(),
                "#[cfg(test)]\nmod directory_enumeration;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod directory_enumeration;".to_owned(),
            ],
            "local",
            "directory_enumeration",
        ),
        (
            LOCAL_SOURCE,
            "mod scan_enumeration;",
            vec![
                "".to_owned(),
                "mod scan_enumeration;\nmod scan_enumeration;".to_owned(),
                "pub mod scan_enumeration;".to_owned(),
                "#[cfg(test)]\nmod scan_enumeration;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod scan_enumeration;".to_owned(),
                "#[cfg_attr(not(test), path = \"alternate.rs\")]\nmod scan_enumeration;".to_owned(),
                "#[adversarial_loader]\nmod scan_enumeration;".to_owned(),
                "mod scan_enumeration { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
            ],
            "local",
            "scan_enumeration",
        ),
        (
            LOCAL_SOURCE,
            "mod directory_coverage;",
            vec![
                "".to_owned(),
                "mod directory_coverage;\nmod directory_coverage;".to_owned(),
                "pub mod directory_coverage;".to_owned(),
                "#[cfg(test)]\nmod directory_coverage;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod directory_coverage;".to_owned(),
                "#[cfg_attr(not(test), path = \"alternate.rs\")]\nmod directory_coverage;"
                    .to_owned(),
                "#[adversarial_loader]\nmod directory_coverage;".to_owned(),
                "mod directory_coverage { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
                "mod directory_coverage;\nmod unknown_directory_coverage;".to_owned(),
            ],
            "local",
            "directory_coverage",
        ),
        (
            local_source.as_str(),
            observation,
            vec![
                "".to_owned(),
                format!("{observation}\n{observation}"),
                observation.replace(
                    "mod source_content_observation",
                    "pub mod source_content_observation",
                ),
                observation.replace("#[cfg(all(windows, test))]\n", ""),
                observation.replace("cfg(all(windows, test))", "cfg(windows)"),
                observation.replace("cfg(all(windows, test))", "cfg(test)"),
                observation.replace("cfg(all(windows, test))", "cfg(any(windows, test))"),
                format!("#[path = \"alternate.rs\"]\n{observation}"),
                format!("#[cfg_attr(test, path = \"alternate.rs\")]\n{observation}"),
                format!("#[adversarial_loader]\n{observation}"),
                observation.replace(';', " { mod generated {} }"),
                "include!(\"alternate.rs\");".to_owned(),
                format!("{observation}\nmod unknown_source_observation;"),
            ],
            "local",
            "source_content_observation",
        ),
        (
            LOCAL_SOURCE,
            "mod preview_source;",
            vec![
                "".to_owned(),
                "mod preview_source;\nmod preview_source;".to_owned(),
                "pub mod preview_source;".to_owned(),
                "#[cfg(test)]\nmod preview_source;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod preview_source;".to_owned(),
                "#[cfg_attr(not(test), path = \"alternate.rs\")]\nmod preview_source;".to_owned(),
                "#[adversarial_loader]\nmod preview_source;".to_owned(),
                "mod preview_source { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
                "mod preview_source;\nmod unknown_preview_source;".to_owned(),
            ],
            "local",
            "preview_source",
        ),
        (
            LOCAL_SOURCE,
            "mod preview_cache_namespace;",
            vec![
                "".to_owned(),
                "mod preview_cache_namespace;\nmod preview_cache_namespace;".to_owned(),
                "pub mod preview_cache_namespace;".to_owned(),
                "#[cfg(test)]\nmod preview_cache_namespace;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod preview_cache_namespace;".to_owned(),
                "#[cfg_attr(not(test), path = \"alternate.rs\")]\nmod preview_cache_namespace;"
                    .to_owned(),
                "#[adversarial_loader]\nmod preview_cache_namespace;".to_owned(),
                "mod preview_cache_namespace { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
                "mod preview_cache_namespace;\nmod unknown_cleanup_namespace;".to_owned(),
            ],
            "local",
            "preview_cache_namespace",
        ),
        (
            LOCAL_SOURCE,
            "mod file_admission;",
            vec![
                "".to_owned(),
                "mod file_admission;\nmod file_admission;".to_owned(),
                "pub mod file_admission;".to_owned(),
                "#[cfg(test)]\nmod file_admission;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod file_admission;".to_owned(),
                "#[cfg_attr(not(test), path = \"alternate.rs\")]\nmod file_admission;".to_owned(),
                "#[adversarial_loader]\nmod file_admission;".to_owned(),
                "mod file_admission { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
                "mod file_admission;\nmod unknown_file_admission;".to_owned(),
            ],
            "local",
            "file_admission",
        ),
        (
            LOCAL_SOURCE,
            signature,
            vec![
                "".to_owned(),
                format!("{signature}\n{signature}"),
                "pub mod media_signature;".to_owned(),
                "#[cfg(test)]\nmod media_signature;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod media_signature;".to_owned(),
                "#[cfg_attr(not(test), path = \"alternate.rs\")]\nmod media_signature;".to_owned(),
                "#[adversarial_loader]\nmod media_signature;".to_owned(),
                "mod media_signature { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
                format!("{signature}\nmod unknown_media_signature;"),
            ],
            "local",
            "media_signature",
        ),
        (
            crate_source.as_str(),
            "mod application_update_runtime;",
            vec![
                "".to_owned(),
                "mod application_update_runtime;\nmod application_update_runtime;".to_owned(),
                "pub mod application_update_runtime;".to_owned(),
                "#[cfg(test)]\nmod application_update_runtime;".to_owned(),
                "#[path = \"alternate.rs\"]\nmod application_update_runtime;".to_owned(),
                "#[cfg_attr(test, path = \"alternate.rs\")]\nmod application_update_runtime;"
                    .to_owned(),
                "#[adversarial_loader]\nmod application_update_runtime;".to_owned(),
                "mod application_update_runtime { mod generated {} }".to_owned(),
                "include!(\"alternate.rs\");".to_owned(),
                "mod application_update_runtime;\nmod unknown_update_runtime;".to_owned(),
            ],
            "crate-parent",
            "application_update_runtime",
        ),
        (
            crate_source.as_str(),
            "#[cfg(feature = \"classification-worker\")]\npub mod classification_worker;",
            vec![
                "pub mod classification_worker;".to_owned(),
                "#[cfg(feature = \"classification-worker\")]\n#[path = \"alternate.rs\"]\npub mod classification_worker;".to_owned(),
            ],
            "crate-parent",
            "classification_worker",
        ),
        (
            crate_source.as_str(),
            fixtures,
            vec![
                "".to_owned(),
                format!("{fixtures}\n{fixtures}"),
                fixtures.replace("pub(crate)", "pub"),
                fixtures.replace("#[cfg(test)]\n", ""),
                fixtures.replace("cfg(test)", "cfg(any(test, windows))"),
                fixtures.replace("../test_support/media_fixtures.rs", "alternate.rs"),
                fixtures.replace("#[path = \"../test_support/media_fixtures.rs\"]\n", ""),
                fixtures.replace(
                    "pub(crate) mod media_fixtures;",
                    "pub(crate) mod media_fixtures { mod generated {} }",
                ),
                format!("#[cfg_attr(test, path = \"alternate.rs\")]\n{fixtures}"),
                format!("#[adversarial_loader]\n{fixtures}"),
                "include!(\"alternate.rs\");".to_owned(),
                format!("{fixtures}\nmod unknown_media_fixtures;"),
            ],
            "crate-parent",
            "media_fixtures",
        ),
    ] {
        assert!(
            source.contains(declaration),
            "the exact {module_name} fixture must match the current source"
        );
        for replacement in replacements {
            let mutated = source.replacen(declaration, &replacement, 1);
            assert_ne!(mutated, source, "the {module_name} mutation must be real");
            let (local, parent) = if source_key == "local" {
                (mutated.as_str(), CRATE_SOURCE)
            } else {
                (LOCAL_SOURCE, mutated.as_str())
            };
            let error = assert_contract(local, parent)
                .expect_err("changing an admitted module must still fail closed");
            assert!(
                error.contains(&format!("availability module topology source {source_key}")),
                "the exact loading owner must reject {replacement:?}: {error}"
            );
        }
    }
}

#[test]
fn root_availability_windows_modules_reject_alternate_generated_or_broader_loading() {
    let source = LOCAL_SOURCE.replace("\r\n", "\n");
    for module_name in [
        "root_location",
        "identity_lookup",
        "relocated_file",
        "viewer_directory",
    ] {
        let declaration = format!("#[cfg(windows)]\nmod {module_name};");
        assert!(source.contains(&declaration), "{module_name}");
        for replacement in [
            String::new(),
            format!("{declaration}\n{declaration}"),
            declaration.replace("mod ", "pub mod "),
            format!("mod {module_name};"),
            declaration.replace("cfg(windows)", "cfg(test)"),
            format!("#[path = \"alternate.rs\"]\n{declaration}"),
            format!("#[cfg_attr(test, path = \"alternate.rs\")]\n{declaration}"),
            format!("#[adversarial_loader]\n{declaration}"),
            declaration.replace(';', " { mod generated {} }"),
            "include!(\"alternate.rs\");".to_owned(),
        ] {
            let mutated = source.replacen(&declaration, &replacement, 1);
            assert_ne!(mutated, source, "{module_name}");
            let error = assert_contract(&mutated, CRATE_SOURCE)
                .expect_err("changing an admitted Windows module must still fail closed");
            assert!(
                error.contains("availability module topology source local"),
                "the exact loading owner must reject {replacement:?}: {error}"
            );
        }
    }
}

#[test]
fn root_availability_catalog_modules_reject_alternate_generated_or_broader_loading() {
    for (source_key, source, declaration, alternate_visibility) in [
        (
            "domain",
            DOMAIN_SOURCE,
            "mod library_metadata_inventory;",
            "pub mod library_metadata_inventory;",
        ),
        (
            "local",
            LOCAL_SOURCE,
            "mod catalog_identity;",
            "pub mod catalog_identity;",
        ),
        (
            "local",
            LOCAL_SOURCE,
            "mod file_revalidation;",
            "pub mod file_revalidation;",
        ),
    ] {
        assert!(
            source.contains(declaration),
            "the exact {source_key} fixture must match the current source"
        );
        for replacement in [
            String::new(),
            format!("{declaration}\n{declaration}"),
            alternate_visibility.to_owned(),
            format!("#[cfg(test)]\n{declaration}"),
            format!("#[path = \"alternate.rs\"]\n{declaration}"),
            format!("#[cfg_attr(not(test), path = \"alternate.rs\")]\n{declaration}"),
            format!("#[adversarial_loader]\n{declaration}"),
            declaration.replace(';', " { mod generated {} }"),
            "include!(\"alternate.rs\");".to_owned(),
        ] {
            let mutated = source.replacen(declaration, &replacement, 1);
            assert_ne!(mutated, source, "the {source_key} mutation must be real");
            let (local, domain) = if source_key == "local" {
                (mutated.as_str(), DOMAIN_SOURCE)
            } else {
                (LOCAL_SOURCE, mutated.as_str())
            };
            let error = assert_availability_exact_source_contract_with_environment(
                local,
                Some(domain),
                Some(METADATA_SOURCE),
                Some(ADAPTERS_SOURCE),
                Some(CRATE_SOURCE),
            )
            .expect_err("changing an admitted catalog module must still fail closed");
            assert!(
                error.contains(&format!("availability module topology source {source_key}")),
                "the exact loading owner must reject {replacement:?}: {error}"
            );
        }
    }
}

#[test]
fn root_availability_search_index_module_retains_exact_windows_loading() {
    let declaration = "#[cfg(windows)]\npub(crate) mod windows_search_index;";
    let adapters_source = ADAPTERS_SOURCE.replace("\r\n", "\n");
    assert!(adapters_source.contains(declaration));
    for replacement in [
        String::new(),
        format!("{declaration}\n{declaration}"),
        declaration.replace("pub(crate)", "pub"),
        declaration.replace("#[cfg(windows)]\n", ""),
        declaration.replace("cfg(windows)", "cfg(test)"),
        format!("#[path = \"alternate.rs\"]\n{declaration}"),
        declaration.replace(';', " { mod generated {} }"),
    ] {
        let mutated = adapters_source.replacen(declaration, &replacement, 1);
        assert_ne!(mutated, adapters_source);
        let error = assert_availability_exact_source_contract_with_environment(
            LOCAL_SOURCE,
            Some(DOMAIN_SOURCE),
            Some(METADATA_SOURCE),
            Some(&mutated),
            Some(CRATE_SOURCE),
        )
        .expect_err("the search index must retain its exact platform module boundary");
        assert!(
            error.contains("availability module topology source adapters-parent"),
            "the adapters module must reject {replacement:?}: {error}"
        );
    }
}

#[test]
fn root_availability_classification_adapters_retain_exact_loading_boundaries() {
    let source = ADAPTERS_SOURCE.replace("\r\n", "\n");
    for declaration in [
        "mod classification_feature_cache;",
        "mod classification_vocabulary;",
        "#[cfg(all(windows, any(feature = \"classification-worker\", test)))]\npub(crate) mod classification_image_input;",
        "#[cfg(any(all(windows, feature = \"classification-worker\"), test))]\nmod classification_installation;",
    ] {
        assert!(source.contains(declaration));
        let broader = if declaration.contains("pub(crate)") {
            declaration.replace("pub(crate)", "pub")
        } else {
            declaration.replace("mod ", "pub mod ")
        };
        for replacement in [
            String::new(),
            format!("{declaration}\n{declaration}"),
            format!("#[path = \"alternate.rs\"]\n{declaration}"),
            declaration.replace(';', " { mod generated {} }"),
            broader,
        ] {
            let mutated = source.replacen(declaration, &replacement, 1);
            assert_ne!(mutated, source);
            assert!(
                assert_availability_exact_source_contract_with_environment(
                    LOCAL_SOURCE,
                    Some(DOMAIN_SOURCE),
                    Some(METADATA_SOURCE),
                    Some(&mutated),
                    Some(CRATE_SOURCE),
                )
                .is_err(),
                "the changed adapter boundary must be rejected: {replacement}"
            );
        }
    }
}

fn assert_contract(local: &str, parent: &str) -> Result<(), String> {
    assert_availability_exact_source_contract_with_environment(
        local,
        Some(DOMAIN_SOURCE),
        Some(METADATA_SOURCE),
        Some(ADAPTERS_SOURCE),
        Some(parent),
    )
}
