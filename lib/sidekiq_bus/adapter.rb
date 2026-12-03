# frozen_string_literal: true

module QueueBus
  module Adapters
    # The sidekiq adapter for queue-bus. It handles enabling, enqueuing, and
    # setting up the heartbeat.
    class Sidekiq < QueueBus::Adapters::Base
      def enabled!
        # know we are using it
        require 'sidekiq'

        # this sidekiq middleware adds in the 'retry' key to the job payload so
        # we ensure sidekiq plays well with resque.
        ::Sidekiq.configure_server do |config|
          config.client_middleware do |chain|
            chain.prepend ::SidekiqBus::Middleware::Client::Retry
          end
        end

        # Sidekiq::Job has existed since 6.3; Sidekiq::Worker is its deprecated alias.
        ::QueueBus::Worker.include ::Sidekiq::Job
      end

      def redis(&)
        ::SidekiqBus.redis(&)
      end

      def enqueue(queue_name, klass, hash)
        ::Sidekiq::Client.push('queue' => queue_name,
                               'class' => klass,
                               'args' => [hash])
      end

      def enqueue_at(epoch_seconds, queue_name, klass, hash)
        ::Sidekiq::Client.push('queue' => queue_name,
                               'class' => klass,
                               'args' => [hash],
                               'at' => epoch_seconds)
      end

      # Sets up the heartbeat to be broadcast via sidekiq. Only enable this when
      # you have disabled the resque heart beat schedule as well, as having both
      # may cause issues.
      #
      # Uses Sidekiq Enterprise periodic jobs when available, otherwise
      # sidekiq-scheduler (which must then be installed).
      #
      # While this will work so long as every time sidekiq boots it triggers this
      # set up. You may consider enabling dynamic schedules to keep all nodes up
      # to date if it ever changes.
      def setup_heartbeat!(queue_name)
        if defined?(::Sidekiq::Enterprise)
          setup_enterprise_heartbeat(queue_name)
        else
          setup_scheduler_heartbeat(queue_name)
        end
      end

      private

      def heartbeat_args
        [::QueueBus::Util.encode('bus_class_proxy' => ::QueueBus::Heartbeat.name)]
      end

      def setup_enterprise_heartbeat(queue_name)
        ::Sidekiq.configure_server do |config|
          config.periodic do |mgr|
            mgr.register(
              '* * * * *', # Runs every minute
              ::QueueBus::Worker.name,
              args: heartbeat_args,
              queue: queue_name
            )
          end
        end
      end

      def setup_scheduler_heartbeat(queue_name)
        begin
          require 'sidekiq-scheduler'
        rescue LoadError
          QueueBus.logger.error('sidekiq-scheduler must be installed!')
          raise
        end

        ::Sidekiq.configure_server do |config|
          config.on(:startup) { schedule_heartbeat(queue_name) }
        end
      end

      def schedule_heartbeat(queue_name)
        ::Sidekiq.set_schedule(
          'sidekiqbus_heartbeat',
          cron: '0 * * * * *', # Runs every minute
          class: ::QueueBus::Worker.name,
          args: heartbeat_args,
          queue: queue_name,
          description: 'Enqueues a heart beat every minute for the queue-bus'
        )

        # If dynamic is enabled, this will propagate through a different mechanism
        return if ::Sidekiq::Scheduler.instance.dynamic

        # despite the docs for SidekiqScheduler, the above entry doesn't hit the memory store
        # until we reload from the redis store:
        ::Sidekiq.reload_schedule!
        # this then allows the updated schedule to be applied:
        ::SidekiqScheduler::Scheduler.instance.reload_schedule!
      end
    end
  end
end
