# frozen_string_literal: true

module SidekiqBus
  # Sidekiq 7+ yields a RedisClient-backed CompatClient from Sidekiq.redis rather than a redis-rb
  # connection. It forwards unknown methods straight to RedisClient#call as raw commands, so
  # redis-rb-only helpers that queue-bus relies on (`sadd?`) have to be added back.
  module RedisCompat
    def self.patch(conn)
      unless conn.respond_to?(:sadd?)
        conn.define_singleton_method(:sadd?) do |key, *members|
          call('SADD', key, *members) != 0
        end
      end

      conn
    end
  end
end
