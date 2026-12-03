# frozen_string_literal: true

require 'spec_helper'

describe 'SidekiqBus.redis' do
  after { SidekiqBus.redis_handler = nil }

  context 'without a redis_handler' do
    it 'yields a Sidekiq connection' do
      expect(SidekiqBus.redis { |r| r.call('PING') }).to eq('PONG')
    end

    it 'supports sadd? on the yielded connection' do
      SidekiqBus.redis { |r| r.call('DEL', 'sidekiq_bus:test_set') }

      expect(SidekiqBus.redis { |r| r.sadd?('sidekiq_bus:test_set', 'a') }).to eq(true)
      expect(SidekiqBus.redis { |r| r.sadd?('sidekiq_bus:test_set', 'a') }).to eq(false)
    end

    it 'is what the adapter uses' do
      expect(QueueBus.redis { |r| r.call('PING') }).to eq('PONG')
    end
  end

  context 'with a redis_handler' do
    it 'routes through the handler' do
      fake = Object.new
      SidekiqBus.redis_handler = ->(&block) { block.call(fake) }

      expect(SidekiqBus.redis { |r| r }).to be(fake)
      expect(QueueBus.redis { |r| r }).to be(fake)
    end

    it 'rejects a handler that is not callable' do
      expect { SidekiqBus.redis_handler = 'nope' }
        .to raise_error(SidekiqBus::ConfigurationError)
    end
  end
end

describe 'Sidekiq web extension' do
  it 'registers the Bus tab' do
    expect(Sidekiq::Web.tabs['Bus']).to eq('bus')
  end

  it 'registers its locales' do
    expect(Sidekiq::Web.locales).to include(a_string_ending_with('sidekiq_bus/web/locales'))
  end
end
