import concurrent.futures
import pathlib
import sqlite3
import tempfile
import unittest
ROOT = pathlib.Path(__file__).resolve().parents[1]

class StorageTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = pathlib.Path(self.tmp.name) / "history.sqlite"
        self.db = sqlite3.connect(self.path)
        self.addCleanup(self.db.close)
        self.schema = (ROOT/"Core/Schema.sql").read_text()
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.executescript(self.schema)

    def test_reopen_upgrade_preserve_unknown(self):
        self.db.execute("INSERT INTO samples(t,state,source) VALUES(100,0,'test')")
        self.db.commit()
        self.db.executescript(self.schema)
        self.assertEqual(self.db.execute("SELECT pct,temp,ma FROM samples").fetchone(), (None,None,None))
        self.assertEqual(self.db.execute("PRAGMA user_version").fetchone()[0], 1)

    def test_transaction(self):
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            self.db.execute("INSERT INTO events VALUES(1,'alert','first')")
            self.db.execute("INSERT INTO activity VALUES(1,'test','test',-2)")
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM events").fetchone()[0], 0)

    def test_parallel_connections(self):
        def insert(i):
            db=sqlite3.connect(self.path,timeout=10)
            with db: db.execute("INSERT INTO events VALUES(?, 'test', 'sample')",(i,))
            db.close()
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            list(pool.map(insert,range(100)))
        self.assertEqual(self.db.execute("SELECT COUNT(DISTINCT t) FROM events").fetchone()[0],100)
        self.assertEqual(self.db.execute("PRAGMA integrity_check").fetchone()[0],"ok")

    def test_retention_windows(self):
        self.db.executemany("INSERT INTO samples(t,pct,state,source) VALUES(?,?,1,'test')",[(1,80),(90000,60),(91000,None)])
        self.db.execute("DELETE FROM samples WHERE t < ?",(86400,))
        self.assertEqual(self.db.execute("SELECT count(*),avg(pct) FROM samples").fetchone(),(2,60))

if __name__=="__main__": unittest.main(verbosity=2)
