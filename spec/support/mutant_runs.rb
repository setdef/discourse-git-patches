# frozen_string_literal: true

# Poka-Yoke Mutation (pym) runs the specs of several mutants at once, each run in a
# process of its own, and gives each run that is going at the same moment another number
# in PYM_WORKER. Most of the processes fork from one that has already read Discourse's
# settings, and has no number. Run 0 keeps Discourse's database and Redis database. Each
# other run takes those of its number, as each process of Discourse's parallel specs does:
# the copy of the database that bin/pym-in-discourse makes with Discourse's parallel:clone
# task, a Redis database after Discourse's, and Discourse's folders for that number.
#
# A run that pym stops in the middle of an example leaves what it put in Redis for
# the next run with its number, so each run starts by emptying it.
RSpec.configure do |config|
  config.before(:suite) do
    next unless (worker = ENV["PYM_WORKER"])
    run = Integer(worker, 10)
    if run.positive?
      ENV["TEST_ENV_NUMBER"] = worker
      database = ActiveRecord::Base.connection_db_config.configuration_hash
      ActiveRecord::Base.establish_connection(
        database.merge(database: "#{database[:database]}_#{run}"),
      )
      redis = GlobalSetting.redis_config
      Discourse.redis = DiscourseRedis.new(redis.merge(db: redis[:db] + run))
    end
    Discourse.redis.flushdb
  end
end
