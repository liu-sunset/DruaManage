"""Compare the shipped daily query with the previous per-plan reads in memory."""
import re
import sqlite3
import unittest
from pathlib import Path

ETS = Path(__file__).resolve().parents[1] / "entry/src/main/ets"
SERVICE = (ETS / "service/MedicationService.ets").read_text(encoding="utf8")
QUERY = SERVICE.split("const TODAY_SQL = `")[1].split("`")[0]


def database():
    db = sqlite3.connect(":memory:")
    schema = (ETS / "db/DbHelper.ets").read_text(encoding="utf8")
    for sql in re.findall(r"`(CREATE TABLE IF NOT EXISTS medication_[^`]+)`|'(CREATE INDEX IF NOT EXISTS idx_med_[^']+)'", schema):
        db.execute(sql[0] or sql[1])
    return db


def previous(db, day):
    plans = db.execute("SELECT id,name,time_minutes FROM medication_plan "
                       "WHERE deleted_at IS NULL ORDER BY time_minutes,id").fetchall()
    checks = db.execute("SELECT plan_id,item_id,status FROM medication_checkin WHERE day_key=?", (day,)).fetchall()
    result = []
    for plan in plans:
        items = db.execute("SELECT id,text,position FROM medication_plan_item "
                           "WHERE plan_id=? AND deleted_at IS NULL ORDER BY position,id", (plan[0],)).fetchall()
        if not items:
            result.append(plan + (None, None, None, None))
        for item in items:
            status = next((s for p, i, s in checks if p == plan[0] and i == item[0]), None)
            result.append(plan + item + (status,))
    return result


class DailyReadTest(unittest.TestCase):
    def setUp(self):
        self.db = database()
        self.addCleanup(self.db.close)

    def test_preserves_empty_plans_soft_deletions_sort_and_checkin_ownership(self):
        db = self.db
        self.assertEqual(db.execute(QUERY, ("day1",)).fetchall(), [])
        db.executescript("""
            INSERT INTO medication_plan VALUES
              (1,'late',900,NULL,0,0),(2,'early',480,NULL,0,0),(3,'',480,NULL,0,0),
              (4,'deleted',0,42,0,0),(5,'empty',900,NULL,0,0);
            INSERT INTO medication_plan_item VALUES
              (1,1,'a',1,NULL,0,0),(2,1,'b',0,NULL,0,0),(3,1,'c',1,NULL,0,0),
              (4,2,'deleted',0,42,0,0),(5,4,'inactive',0,NULL,0,0),(6,3,'d',0,NULL,0,0);
            INSERT INTO medication_checkin VALUES
              (1,1,'day1',1,0),(1,1,'day2',2,0),(1,2,'day1',2,0),
              (3,3,'day1',1,0),(2,4,'day1',1,0),(4,5,'day1',1,0);
        """)
        for day in ["day1", "day2", "day3"]:
            self.assertEqual(db.execute(QUERY, (day,)).fetchall(), previous(db, day))

    def test_query_count_independent_of_plan_count(self):
        db = self.db
        for i in range(1, 21):
            db.execute("INSERT INTO medication_plan VALUES (?, '', 600, NULL, 0, 0)", (i,))
            for j in range(30):
                key = 30 * i + j
                db.execute("INSERT INTO medication_plan_item VALUES (?, ?, 'x', ?, NULL, 0, 0)", (key, i, j))
                db.execute("INSERT INTO medication_checkin VALUES (?, ?, 'today', 1, 0)", (i, key))
        calls = []
        db.set_trace_callback(calls.append)
        expected = previous(db, "today")
        self.assertEqual(len(calls), 22)
        calls.clear()
        self.assertEqual(db.execute(QUERY, ("today",)).fetchall(), expected)
        self.assertEqual(len(calls), 1)
