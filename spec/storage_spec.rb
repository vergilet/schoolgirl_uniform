# frozen_string_literal: true

require "spec_helper"

RSpec.describe SchoolgirlUniform::Storage do
  shared_examples "a store" do
    it "reads, writes and deletes values" do
      expect(store.read("k")).to be_nil

      store.write("k", "payload-1")
      expect(store.read("k")).to eq("payload-1")

      store.write("k", "payload-2")
      expect(store.read("k")).to eq("payload-2")

      store.delete("k")
      expect(store.read("k")).to be_nil
    end
  end

  describe SchoolgirlUniform::Storage::Session do
    let(:store) { described_class.new({}) }

    it_behaves_like "a store"
  end

  describe SchoolgirlUniform::Storage::Cache do
    let(:cache) { ActiveSupport::Cache::MemoryStore.new }
    let(:store) { described_class.new(cache: cache, expires_in: 1.hour) }

    it_behaves_like "a store"

    it "namespaces keys and sets the expiry" do
      expect(cache).to receive(:write).with("schoolgirl_uniform:k", "v", expires_in: 1.hour)
      store.write("k", "v")
    end

    it "refuses a cache that stores nothing" do
      expect { described_class.new(cache: ActiveSupport::Cache::NullStore.new) }
        .to raise_error(ArgumentError, /dev:cache/)
    end
  end

  describe SchoolgirlUniform::Storage::Redis do
    let(:fake_redis_class) do
      Class.new do
        attr_reader :data, :expiries

        def initialize
          @data = {}
          @expiries = {}
        end

        def get(key)
          @data[key]
        end

        def del(key)
          @data.delete(key)
        end

        def set(key, value, ex: nil)
          raise ArgumentError, "ERR invalid expire time in 'set' command" if ex && ex <= 0

          @expiries[key] = ex
          @data[key] = value
        end
      end
    end
    let(:redis) { fake_redis_class.new }
    let(:store) { described_class.new(redis: redis, expires_in: 2.hours) }

    it_behaves_like "a store"

    it "namespaces keys and sets the expiry" do
      store.write("k", "v")
      expect(redis.data).to eq("schoolgirl_uniform:k" => "v")
      expect(redis.expiries).to eq("schoolgirl_uniform:k" => 7200)
    end

    it "keeps answers without expiry when expires_in is nil" do
      forever = described_class.new(redis: redis, expires_in: nil)
      forever.write("k", "v")
      expect(forever.read("k")).to eq("v")
      expect(redis.expiries).to eq("schoolgirl_uniform:k" => nil)
    end

    it "works with a connection pool" do
      pool_class = Struct.new(:conn) do
        def with
          yield(conn)
        end
      end
      pool = pool_class.new(redis)
      pooled = described_class.new(redis: pool)
      pooled.write("k", "v")
      expect(pooled.read("k")).to eq("v")
    end
  end

  describe SchoolgirlUniform::Storage::Database do
    let(:store) { described_class.new(expires_in: 1.hour) }
    let(:drafts) { SchoolgirlUniform::Storage::Database::Draft }

    it_behaves_like "a store"

    it "ignores and purges expired drafts" do
      store.write("old", "1")
      store.write("new", "2")
      drafts.where(key: "old").update_all(updated_at: 2.hours.ago)

      expect(store.read("old")).to be_nil
      expect(store.purge_expired).to eq(1)
      expect(drafts.pluck(:key)).to eq(["new"])
    end
  end

  describe SchoolgirlUniform::Storage::Encrypted do
    let(:inner) { HashStore.new }
    let(:store) { described_class.new(inner) }

    it "round-trips answers while the inner store only sees ciphertext" do
      # Values with spaces: the encrypted string is Base64, which has none, so
      # they can't appear in it by chance.
      store.write("k", { "name" => "Ann Smith", "password" => "top secret" })
      expect(store.read("k")).to eq("name" => "Ann Smith", "password" => "top secret")
      expect(inner.read("k")).to match(/\A[A-Za-z0-9+\/=-]+\z/)
        .and(satisfy { |raw| !raw.include?("top secret") && !raw.include?("Ann Smith") })
    end

    it "treats tampered or foreign values as missing" do
      inner.write("k", "not-encrypted")
      expect(store.read("k")).to be_nil
    end
  end

  describe ".build" do
    def build(type, options = {})
      described_class.build(type, options, session: {})
    end

    it "uses the session as is" do
      expect(build(:session)).to be_a(SchoolgirlUniform::Storage::Session)
      expect(build(nil)).to be_a(SchoolgirlUniform::Storage::Session)
    end

    it "builds other stores by name, encrypted" do
      expect(build(:cache, cache: ActiveSupport::Cache::MemoryStore.new).store).to be_a(SchoolgirlUniform::Storage::Cache)
      expect(build(:redis, redis: Object.new).store).to be_a(SchoolgirlUniform::Storage::Redis)
      expect(build(:database).store).to be_a(SchoolgirlUniform::Storage::Database)
      expect(build(:database)).to be_a(SchoolgirlUniform::Storage::Encrypted)
    end

    it "accepts a custom store object or class" do
      expect(build(HashStore.instance).store).to be(HashStore.instance)
      expect(build(HashStore).store).to be_a(HashStore)
    end

    it "rejects anything else" do
      expect { build(:mongo) }.to raise_error(ArgumentError, /Unknown/)
    end
  end
end
