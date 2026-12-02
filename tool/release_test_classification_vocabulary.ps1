$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "release/release_classification_vocabulary.ps1")

Invoke-AmeClassificationVocabularyPython @(
    (Join-Path $PSScriptRoot "release/release_test_classification_vocabulary.py")
)
