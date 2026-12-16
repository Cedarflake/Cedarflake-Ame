use crate::domain::ScanError;
use crate::domain::photo_place::{LocatedPhoto, PhotoCoordinates, PhotoPlace};
use std::sync::OnceLock;

const RANGE_KM: f64 = 35.;
const EARTH_RADIUS_KM: f64 = 6371.0088;
const CELL: i32 = 10_000;
const COLUMNS: i32 = 3600;
const ROWS: i32 = 1800;

type City = (u32, i32, i32, String, String, String);

struct Directory {
    cities: Vec<City>,
    by_latitude: Vec<usize>,
}

fn invalid() -> ScanError {
    ScanError::new(
        "photo_place_unavailable",
        "The offline place name could not be resolved",
    )
}

fn directory() -> Result<&'static Directory, ScanError> {
    static CITIES: OnceLock<Option<Directory>> = OnceLock::new();
    CITIES
        .get_or_init(|| {
            let cities: Vec<City> = serde_json::from_str(include_str!("places.json")).ok()?;
            let mut by_latitude: Vec<_> = (0..cities.len()).collect();
            by_latitude.sort_unstable_by_key(|&i| (cities[i].1, cities[i].0));
            Some(Directory {
                cities,
                by_latitude,
            })
        })
        .as_ref()
        .ok_or_else(invalid)
}

fn radians(value: i32) -> f64 {
    (f64::from(value) / 100_000.).to_radians()
}

fn nearest(point: PhotoCoordinates, cities: &Directory) -> Option<u32> {
    // The latitude band excludes distant cities without cutting off the date line.
    let latitude = point.latitude_e5;
    let band = ((RANGE_KM / EARTH_RADIUS_KM).to_degrees() * 100_000.).ceil() as i32;
    let from = cities
        .by_latitude
        .partition_point(|&index| cities.cities[index].1 < latitude - band);
    let cosine = radians(latitude).cos();
    let mut best = (RANGE_KM / (2. * EARTH_RADIUS_KM)).sin().powi(2);
    let mut choice = None;
    for &index in &cities.by_latitude[from..] {
        let (id, lat, lon, ..) = cities.cities[index];
        if lat > latitude + band {
            break;
        }
        let dy = (radians(lat - latitude) * 0.5).sin();
        let dx = (radians(lon - point.longitude_e5) * 0.5).sin();
        let haversine = dy * dy + cosine * radians(lat).cos() * dx * dx;
        if haversine < best {
            choice = Some(id);
            best = haversine;
        }
    }
    choice
}

fn cell_id(point: PhotoCoordinates) -> u32 {
    let row = ((point.latitude_e5 + 9_000_000) / CELL).min(ROWS - 1);
    let col = (point.longitude_e5 + 18_000_000) / CELL % COLUMNS;
    (1 + row * COLUMNS + col) as u32
}

pub(super) fn locate(coordinates: PhotoCoordinates) -> Result<LocatedPhoto, ScanError> {
    if !coordinates.valid() {
        return Err(invalid());
    }
    let area_id = nearest(coordinates, directory()?).unwrap_or_else(|| cell_id(coordinates));
    Ok(LocatedPhoto {
        coordinates,
        area_id,
    })
}

pub(crate) fn area(id: u32) -> Result<PhotoPlace, ScanError> {
    if (1..=(ROWS * COLUMNS) as u32).contains(&id) {
        let cell = id as i32 - 1;
        return Ok(PhotoPlace {
            id,
            center: PhotoCoordinates {
                latitude_e5: (cell / COLUMNS) * CELL - 9_000_000 + CELL / 2,
                longitude_e5: (cell % COLUMNS) * CELL - 18_000_000 + CELL / 2,
            },
            english: String::new(),
            chinese: String::new(),
            japanese: String::new(),
        });
    }
    let cities = &directory()?.cities;
    let index = cities
        .binary_search_by_key(&id, |entry| entry.0)
        .map_err(|_| invalid())?;
    let (_, latitude_e5, longitude_e5, en, zh, ja) = &cities[index];
    Ok(PhotoPlace {
        id,
        center: PhotoCoordinates {
            latitude_e5: *latitude_e5,
            longitude_e5: *longitude_e5,
        },
        english: en.clone(),
        chinese: zh.clone(),
        japanese: ja.clone(),
    })
}
