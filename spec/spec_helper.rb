# frozen_string_literal: true

require 'timecop'
require 'queue-bus'
require 'adapter/support'
reset_test_adapter

# Each appraisal gemfile gets its own Redis database so the gemfiles can run in parallel without
# `flushdb` in one run wiping data out from under another. Outside appraisal (or when REDIS_URL is
# set explicitly) behavior is unchanged: database 15 by default.
unless ENV['REDIS_URL']
  gemfiles = Dir[File.expand_path('../gemfiles/*.gemfile', __dir__)]
  index = gemfiles.index(File.expand_path(ENV['BUNDLE_GEMFILE'].to_s))
  ENV['REDIS_URL'] = "redis://localhost:6379/#{index ? 14 - index : 15}"
end

require 'fileutils'

# Ensuring log file exist and are ready for running specs.
log_file = File.join(__dir__, '../log/test.log')
FileUtils.mkdir_p(File.dirname(log_file))
FileUtils.touch(log_file)

logger = Logger.new(File.open(log_file, 'a'))

if Sidekiq.respond_to?(:default_configuration)
  Sidekiq.default_configuration.logger = logger
else
  Sidekiq.logger = logger
end
QueueBus.logger = logger

# Sidekiq 8.1 deprecates `require 'sidekiq/testing'` in favor of Sidekiq.testing!.
if Sidekiq.respond_to?(:testing!)
  Sidekiq.testing!(:fake)
else
  require 'sidekiq/testing'
end
# Sidekiq::Config#default_capsule needs this; Sidekiq only requires it from the CLI boot path.
require 'sidekiq/capsule' if Sidekiq.respond_to?(:default_configuration)

module QueueBus
  class Runner
    def self.value
      @value ||= 0
    end

    class << self
      attr_reader :attributes
    end

    def self.run(attrs)
      @value ||= 0
      @value += 1
      @attributes = attrs
    end

    def self.reset
      @value = nil
      @attributes = nil
    end
  end

  class Runner1 < Runner
  end

  class Runner2 < Runner
  end
end

def sidekiq_config
  Sidekiq.respond_to?(:default_configuration) ? Sidekiq.default_configuration : Sidekiq
end

def test_sub(event_name, queue = 'default')
  matcher = { 'bus_event_type' => event_name }
  QueueBus::Subscription.new(queue, event_name, '::QueueBus::Rider', matcher, nil)
end

def test_list(*args)
  out = QueueBus::SubscriptionList.new
  args.each do |sub|
    out.add(sub)
  end
  out
end

RSpec.configure do |config|
  config.run_all_when_everything_filtered = true
  config.filter_run focus: true
  config.alias_example_to :fit, focus: true

  config.mock_with :rspec do |c|
    c.syntax = :expect
  end
  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.before(:each) do
    reset_test_adapter
    Sidekiq::Testing.disable!
  end
  config.after(:each) do
    begin
      QueueBus.redis(&:flushdb)
    rescue StandardError
    end
    QueueBus.send(:reset)
    QueueBus::Runner1.reset
    QueueBus::Runner2.reset
  end
end
