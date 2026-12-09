//! The libSQL Rust client, which speaks Hrana 3 over JSON, against a running server:
//! SQL_URL=http://127.0.0.1:9198 cargo run
use libsql::{Builder, named_params};

#[tokio::main]
async fn main() {
    let url = std::env::var("SQL_URL").unwrap_or_else(|_| "http://127.0.0.1:9198".to_owned());
    let db = Builder::new_remote(url, String::new())
        .build()
        .await
        .unwrap();
    let conn = db.connect().unwrap();

    conn.execute("DROP TABLE IF EXISTS rust_test", ())
        .await
        .unwrap();
    conn.execute(
        "CREATE TABLE rust_test(id INTEGER PRIMARY KEY, name TEXT, data BLOB)",
        (),
    )
    .await
    .unwrap();
    let inserted = conn
        .execute(
            "INSERT INTO rust_test(name, data) VALUES (?1, ?2)",
            libsql::params!["ada", vec![0u8, 1]],
        )
        .await
        .unwrap();
    assert_eq!(inserted, 1);
    assert_eq!(conn.last_insert_rowid(), 1);

    // Rows come back over `/v3/cursor`.
    let mut rows = conn
        .query(
            "SELECT name, data FROM rust_test WHERE id = :id",
            named_params! {":id": 1},
        )
        .await
        .unwrap();
    let row = rows.next().await.unwrap().unwrap();
    assert_eq!(row.column_name(0), Some("name"));
    assert_eq!(row.get::<String>(0).unwrap(), "ada");
    assert_eq!(row.get::<Vec<u8>>(1).unwrap(), [0, 1]);
    assert!(rows.next().await.unwrap().is_none());

    conn.execute_transactional_batch(
        "INSERT INTO rust_test(name) VALUES ('bob'); INSERT INTO rust_test(name) VALUES ('carol');",
    )
    .await
    .unwrap();
    let failed = conn
        .execute_transactional_batch(
            "INSERT INTO rust_test(name) VALUES ('dave'); INSERT INTO rust_test(id) VALUES (1);",
        )
        .await;
    assert!(failed.is_err());
    let mut count = conn
        .query("SELECT count(*) FROM rust_test", ())
        .await
        .unwrap();
    let count = count.next().await.unwrap().unwrap().get::<i64>(0).unwrap();
    assert_eq!(count, 3, "the failed batch rolled back");

    // Interactive transactions fail at once and point at batches.
    let error = match conn.transaction().await {
        Ok(_) => panic!("interactive transactions are not supported"),
        Err(error) => error.to_string(),
    };
    assert!(error.contains("batch"), "{error}");
    println!("ok");
}
