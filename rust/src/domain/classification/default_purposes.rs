use super::{CategoryDefinition, ClassificationError, ClassificationRevision, Taxonomy};

pub(crate) struct DefaultPurposeRefinement {
    pub category: &'static str,
    pub previous: ClassificationRevision,
    pub replacement: ClassificationRevision,
}

impl DefaultPurposeRefinement {
    pub fn admits(&self, previous: &CategoryDefinition, replacement: &CategoryDefinition) -> bool {
        previous.id().as_str() == self.category
            && replacement.id() == previous.id()
            && previous.label() == replacement.label()
            && previous.semantic_revision() == self.previous
            && replacement.semantic_revision() == self.replacement
    }
}

// Only these measured default revisions retain the same broad-purpose browsing meaning.
pub(crate) fn refinements() -> [DefaultPurposeRefinement; 3] {
    [
        DefaultPurposeRefinement {
            category: "illustration",
            previous: ClassificationRevision::from_bytes([
                0x9c, 0x9a, 0x81, 0xe7, 0x5a, 0x70, 0xfd, 0x81, 0x49, 0x48, 0xee, 0x5a, 0xa6, 0x33,
                0xcd, 0xd8, 0x4e, 0xe2, 0x8e, 0x96, 0x02, 0x0e, 0x8c, 0x5c, 0x7b, 0xd3, 0x15, 0x20,
                0x6f, 0x5a, 0x96, 0x20,
            ]),
            replacement: ClassificationRevision::from_bytes([
                0xd3, 0xe3, 0x9e, 0xc1, 0xa8, 0x14, 0x43, 0x12, 0xcd, 0x22, 0xc5, 0xdc, 0x8f, 0xc8,
                0xb3, 0xc5, 0x44, 0xeb, 0xa7, 0x8f, 0x05, 0x50, 0x37, 0xde, 0x02, 0x56, 0x22, 0xcf,
                0x55, 0x25, 0x64, 0xaf,
            ]),
        },
        DefaultPurposeRefinement {
            category: "photo",
            previous: ClassificationRevision::from_bytes([
                0x72, 0x81, 0x0c, 0x2d, 0x83, 0x98, 0x21, 0xbf, 0xa3, 0x33, 0x96, 0x06, 0xcd, 0x45,
                0x59, 0x8d, 0x62, 0x8d, 0x4e, 0x73, 0x18, 0x37, 0xf8, 0x47, 0x66, 0x7f, 0x0f, 0x22,
                0xba, 0x45, 0x29, 0xb5,
            ]),
            replacement: ClassificationRevision::from_bytes([
                0x36, 0x87, 0x6c, 0xc8, 0xc8, 0x66, 0x8c, 0x70, 0xd9, 0x32, 0x47, 0x7d, 0x95, 0x94,
                0x23, 0x3b, 0x00, 0xa9, 0xe0, 0x8b, 0x3e, 0xbe, 0x4d, 0x57, 0xd5, 0x46, 0xa5, 0xd1,
                0xff, 0x4a, 0x73, 0x66,
            ]),
        },
        DefaultPurposeRefinement {
            category: "other",
            previous: ClassificationRevision::from_bytes([
                0xbc, 0x0c, 0xd6, 0x0a, 0xac, 0x3a, 0xaf, 0x3a, 0x12, 0xb7, 0xb3, 0x14, 0x01, 0xab,
                0x63, 0xfa, 0x0c, 0x0c, 0x5f, 0x2d, 0x2c, 0xde, 0xfc, 0xcd, 0x3a, 0x75, 0xdb, 0xdb,
                0x1d, 0x5e, 0x79, 0xc8,
            ]),
            replacement: ClassificationRevision::from_bytes([
                0x0c, 0x72, 0x03, 0x52, 0x3c, 0xb6, 0x41, 0x37, 0x7e, 0x18, 0x42, 0xa7, 0x79, 0xb5,
                0x2d, 0x79, 0x23, 0x95, 0x5d, 0x29, 0xe2, 0x86, 0xd6, 0x87, 0x5c, 0x1e, 0xf0, 0xd9,
                0xb0, 0x1e, 0x2c, 0x36,
            ]),
        },
    ]
}

pub(crate) fn refine(
    current: &Taxonomy,
    defaults: &Taxonomy,
) -> Result<Option<Taxonomy>, ClassificationError> {
    let refinements = refinements();
    let mut changed = false;
    let mut categories = Vec::with_capacity(current.categories().len());
    for category in current.categories() {
        let refinement = refinements.iter().find(|refinement| {
            refinement.category == category.id().as_str()
                && refinement.previous == category.semantic_revision()
        });
        let Some(refinement) = refinement else {
            categories.push(category.clone());
            continue;
        };
        let replacement = defaults
            .categories()
            .iter()
            .find(|definition| {
                definition.id() == category.id()
                    && definition.semantic_revision() == refinement.replacement
            })
            .ok_or(ClassificationError::ClassificationRulesChanged)?;
        categories.push(replacement.renamed(category.label().into())?);
        changed = true;
    }
    if changed {
        Taxonomy::new(categories).map(Some)
    } else {
        Ok(None)
    }
}
