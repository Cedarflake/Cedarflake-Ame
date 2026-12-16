use super::*;
use image::{Rgb, RgbImage};
use std::fs;

#[test]
fn external_viewer_guards_unregistered_sources_and_rejects_a_replacement() {
    let temp = tempfile::tempdir().expect("directory");
    let path = temp.path().join("相册 1.png");
    RgbImage::from_pixel(9, 7, Rgb([12, 32, 75]))
        .save(&path)
        .expect("image");
    let bytes = fs::read(&path).expect("before");
    let photo = inspect(path.to_str().expect("utf8")).expect("read");
    assert_eq!((photo.asset.width, photo.asset.height), (9, 7));
    let lease = acquire(&photo).expect("guarded read");
    assert_eq!(fs::read(lease.path()).expect("leased bytes"), bytes);
    assert!(fs::rename(&path, temp.path().join("moved.png")).is_err());
    drop(lease);
    fs::rename(&path, temp.path().join("moved.png")).expect("release");
    fs::write(&path, bytes).expect("replacement");
    assert!(acquire(&photo).is_err());
    for path in [
        r"..\item.png",
        r"\\host\folder\a.png",
        r"C:\folder\..\a.png",
        r"C:\a.png:other",
    ] {
        assert!(inspect(path).is_err());
    }
}

#[test]
fn viewer_window_is_bounded_and_non_recursive_and_keeps_the_requested_position() {
    let temp = tempfile::tempdir().expect("directory");
    for index in 0..95 {
        fs::write(temp.path().join(format!("{index:02}.PNG")), b"").expect("candidate");
    }
    fs::create_dir(temp.path().join("45a.png")).expect("folder");
    fs::write(temp.path().join("45b.txt"), b"").expect("other");
    let path = temp.path().join("45.PNG");
    let result = neighbors(path.to_str().unwrap()).expect("neighbors");
    assert_eq!(result.total, 95);
    assert_eq!(result.first_index + u64::from(result.selected), 45);
    assert_eq!(result.paths.len(), 65);
    assert_eq!(
        result.paths[result.selected as usize],
        path.to_str().unwrap()
    );
    assert!(result.paths[result.selected as usize + 1].ends_with("46.PNG"));
    assert!(inspect(path.to_str().unwrap()).is_err());
}
