# frozen_string_literal: true

require_relative "memory_redis"

RSpec.describe MemoryRedis do
  let(:redis) { described_class.new }

  before { redis.zadd("key", [[1, "one"], [2.5, "two"], [4, "four"]]) }

  def members = redis.sets["key"].keys

  it "removes the members whose scores are in the range, ends included" do
    redis.zremrangebyscore("key", 2.5, 4)
    expect(members).to eq(["one"])
  end

  it "reads the ends of a range as Redis does, as numbers or text" do
    redis.zremrangebyscore("key", "-inf", "1")
    expect(members).to eq(%w[two four])
    redis.zremrangebyscore("key", "3", "+inf")
    expect(members).to eq(["two"])
    redis.zremrangebyscore("key", "2.5", 2.5)
    expect(members).to be_empty
  end

  ["", "x", "1x", nil, "("].each do |end_of_range|
    it "refuses a range with #{end_of_range.inspect} at either end, as Redis does" do
      [[end_of_range, 1], [0, end_of_range]].each do |range|
        expect { redis.zremrangebyscore("key", *range) }.to raise_error(
          described_class::Error,
          "ERR min or max is not a float",
        )
      end
      expect(members.size).to eq(3)
    end
  end
end
