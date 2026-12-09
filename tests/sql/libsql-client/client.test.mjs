// The libSQL TypeScript client against a running server: SQL_URL=http://127.0.0.1:9198 node --test
import { createClient } from '@libsql/client';
import assert from 'node:assert/strict';
import test from 'node:test';

const client = createClient({ url: process.env.SQL_URL ?? 'http://127.0.0.1:9198' });

test('execute and batch', async () => {
    await client.execute('DROP TABLE IF EXISTS client_test');
    await client.execute('CREATE TABLE client_test(id INTEGER PRIMARY KEY, name TEXT, data BLOB)');
    const inserted = await client.execute({
        sql: 'INSERT INTO client_test(name, data) VALUES (:name, :data)',
        args: { name: 'ada', data: new Uint8Array([0, 1]) },
    });
    assert.equal(inserted.rowsAffected, 1);
    assert.equal(inserted.lastInsertRowid, 1n);
    const results = await client.batch([
        { sql: 'INSERT INTO client_test(name) VALUES (?)', args: ['bob'] },
        'SELECT id, name, data FROM client_test ORDER BY id',
    ], 'write');
    assert.deepEqual(results[1].rows.map((row) => row.name), ['ada', 'bob']);
    assert.deepEqual([...new Uint8Array(results[1].rows[0].data)], [0, 1]);
    await assert.rejects(client.batch([
        'INSERT INTO client_test(name) VALUES (\'carol\')',
        'INSERT INTO client_test(id) VALUES (1)',
    ], 'write'));
    const count = await client.execute('SELECT count(*) AS n FROM client_test');
    assert.equal(count.rows[0].n, 2, 'the failed batch rolled back');
});

test('interactive transactions fail at once', async () => {
    await assert.rejects(async () => {
        const tx = await client.transaction('write');
        await tx.execute('SELECT 1');
        await tx.commit();
    });
});
