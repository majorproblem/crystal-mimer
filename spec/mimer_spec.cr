require "./spec_helper"

describe Mimer do
  describe "connection" do
    it "opens and closes a connection" do
      with_db do |db|
        val = db.query_one "SELECT 1 FROM SYSTEM.ONEROW", as: Int32
        val.should eq(1)
      end
    end

    it "raises on bad credentials" do
      expect_raises(DB::Error) do
        DB.open("mimer://nobody:wrongpass@/#{MIMER_DATABASE}") do |db|
          db.query_one "SELECT 1 FROM SYSTEM.ONEROW", as: Int32
        end
      end
    end
  end

  describe "DDL" do
    it "creates and drops a table" do
      with_db do |db|
        db.exec "CREATE TABLE mimer_test_ddl (id INTEGER, name NVARCHAR(100))"
        db.exec "DROP TABLE mimer_test_ddl"
      end
    end
  end

  describe "DML" do
    before_each do
      with_db { |db| db.exec "CREATE TABLE mimer_test (id INTEGER, name NVARCHAR(100), active BOOLEAN, score DOUBLE PRECISION)" }
    end

    after_each do
      with_db { |db| db.exec "DROP TABLE mimer_test" }
    end

    it "inserts and queries rows" do
      with_db do |db|
        db.exec "INSERT INTO mimer_test VALUES (?, ?, ?, ?)", 1, "Alice", true, 9.5
        db.exec "INSERT INTO mimer_test VALUES (?, ?, ?, ?)", 2, "Bob", false, 7.3

        rows = [] of {Int32, String, Bool, Float64}
        db.query "SELECT id, name, active, score FROM mimer_test ORDER BY id" do |rs|
          rs.each do
            rows << {rs.read(Int32), rs.read(String), rs.read(Bool), rs.read(Float64)}
          end
        end

        rows.size.should eq(2)
        rows[0].should eq({1, "Alice", true, 9.5})
        rows[1].should eq({2, "Bob", false, 7.3})
      end
    end

    it "reads NULL as nilable type" do
      with_db do |db|
        db.exec "INSERT INTO mimer_test (id) VALUES (?)", 99

        name = db.query_one "SELECT name FROM mimer_test WHERE id = ?", 99, as: String?
        name.should be_nil
      end
    end

    it "handles Int64 columns" do
      with_db do |db|
        begin
          db.exec "CREATE TABLE mimer_test_bigint (val BIGINT)"
          db.exec "INSERT INTO mimer_test_bigint VALUES (?)", 9_223_372_036_854_775_807_i64
          val = db.query_one "SELECT val FROM mimer_test_bigint", as: Int64
          val.should eq(9_223_372_036_854_775_807_i64)
        ensure
          db.exec "DROP TABLE mimer_test_bigint"
        end
      end
    end
  end

  describe "transactions" do
    before_each do
      with_db { |db| db.exec "CREATE TABLE mimer_test_tx (id INTEGER)" }
    end

    after_each do
      with_db { |db| db.exec "DROP TABLE mimer_test_tx" }
    end

    it "commits a transaction" do
      with_db do |db|
        db.transaction do |tx|
          tx.connection.exec "INSERT INTO mimer_test_tx VALUES (?)", 1
        end
        count = db.query_one "SELECT COUNT(*) FROM mimer_test_tx", as: Int32
        count.should eq(1)
      end
    end

    it "rolls back a transaction" do
      with_db do |db|
        begin
          db.transaction do |tx|
            tx.connection.exec "INSERT INTO mimer_test_tx VALUES (?)", 1
            raise "intentional rollback"
          end
        rescue
        end
        count = db.query_one "SELECT COUNT(*) FROM mimer_test_tx", as: Int32
        count.should eq(0)
      end
    end
  end

  describe "scalar queries" do
    it "queries a constant" do
      with_db do |db|
        val = db.query_one "SELECT 42 FROM SYSTEM.ONEROW", as: Int32
        val.should eq(42)
      end
    end

    it "queries a string constant" do
      with_db do |db|
        val = db.query_one "SELECT 'hello' FROM SYSTEM.ONEROW", as: String
        val.should eq("hello")
      end
    end
  end
end
