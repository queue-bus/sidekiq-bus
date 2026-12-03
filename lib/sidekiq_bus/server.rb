# frozen_string_literal: true

require 'sidekiq/web'

module SidekiqBus
  module Server
    # The registered QueueBus::Application for name, or nil if there isn't one.
    def self.registered_application(name)
      return if name.to_s.strip.empty?

      key = ::QueueBus::Application.normalize(name)
      ::QueueBus::Application.all.find { |bus_app| bus_app.app_key == key }
    end

    def self.registered(app)
      app.get('/bus') do
        # you can define @instance_variables for passing into template
        # Sidekiq uses erb for its templates so you should do it aswell
        erb File.read(File.join(File.dirname(__FILE__), 'server/views/bus.erb'))
      end

      # Authorization is the host app's job: Sidekiq::Web has no per-user permissions, so it
      # must be mounted behind authentication (see README). Here we only refuse names that
      # are not registered bus applications.
      app.post '/bus/unsubscribe' do
        bus_app = SidekiqBus::Server.registered_application(request.params['name'])
        halt(404) unless bus_app

        bus_app.unsubscribe
        redirect "#{root_path}bus"
      end
    end

    class Helpers
      class << self
        def parse_query(query_string)
          has_open_brace = query_string.include?('{')
          has_close_brace = query_string.include?('}')
          has_multiple_lines = query_string.include?("\n")
          has_colon = query_string.include?(':')
          has_comma = query_string.include?(',')
          has_quote = query_string.include?('"')

          exception = nil

          # first let's see if it parses
          begin
            query_attributes = JSON.parse(query_string)
            raise 'Not a JSON Object' unless query_attributes.is_a?(Hash)
          rescue Exception => e
            exception = e
          end
          return query_attributes unless exception

          if query_attributes
            # it parsed but it's something else
            if query_attributes.is_a?(Array) && query_attributes.length == 1
              # maybe it's the thing from the queue
              json_string = query_attributes.first
              fixed = begin
                JSON.parse(json_string)
              rescue StandardError
                nil
              end
              return fixed if fixed
            end

            # something else?
            raise exception
          end

          if !has_open_brace && !has_close_brace
            # maybe they just forgot the braces
            fixed = begin
              JSON.parse("{ #{query_string} }")
            rescue StandardError
              nil
            end
            return fixed if fixed
          end

          unless has_open_brace
            # maybe they just forgot the braces
            fixed = begin
              JSON.parse("{ #{query_string}")
            rescue StandardError
              nil
            end
            return fixed if fixed
          end

          unless has_close_brace
            # maybe they just forgot the braces
            fixed = begin
              JSON.parse("#{query_string} }")
            rescue StandardError
              nil
            end
            return fixed if fixed
          end

          if !has_multiple_lines && !has_colon && !has_open_brace && !has_close_brace
            # we say they just put a bus_event type here, so help them out
            return { 'bus_event_type' => query_string, 'more_here' => true }
          end

          if has_colon && !has_quote
            # maybe it's some search syntax like this: field: value other: true, etc
            # maybe use something like this later: https://github.com/dxwcyber/search-query-parser

            # quote all the strings, (simply) tries to avoid integers
            test_query = query_string.gsub(/([a-zA-Z]\w*)/, '"\0"')
            test_query.gsub!("\n", ",\n") unless has_comma
            test_query = "{ #{test_query} }" if !has_open_brace && !has_close_brace

            fixed = begin
              JSON.parse(test_query)
            rescue StandardError
              nil
            end
            return fixed if fixed
          end

          if has_open_brace && has_close_brace
            # maybe the whole thing is a hash output from a hash.inspect log
            ruby_hash_text = query_string.clone
            # https://stackoverflow.com/questions/1667630/how-do-i-convert-a-string-object-into-a-hash-object
            # Transform object string symbols to quoted strings
            ruby_hash_text.gsub!(/([{,]\s*):([^>\s]+)\s*=>/, '\1"\2"=>')
            # Transform object string numbers to quoted strings
            ruby_hash_text.gsub!(/([{,]\s*)([0-9]+\.?[0-9]*)\s*=>/, '\1"\2"=>')
            # Transform object value symbols to quotes strings
            ruby_hash_text.gsub!(/([{,]\s*)(".+?"|[0-9]+\.?[0-9]*)\s*=>\s*:([^,}\s]+\s*)/,
                                 '\1\2=>"\3"')
            # Transform array value symbols to quotes strings
            ruby_hash_text.gsub!(/([\[,]\s*):([^,\]\s]+)/, '\1"\2"')
            # fix up nil situation
            ruby_hash_text.gsub!('=>nil', '=>null')
            # Transform object string object value delimiter to colon delimiter
            ruby_hash_text.gsub!(/([{,]\s*)(".+?"|[0-9]+\.?[0-9]*)\s*=>/, '\1\2:')
            fixed = begin
              JSON.parse(ruby_hash_text)
            rescue StandardError
              nil
            end
            return fixed if fixed
          end

          raise exception
        end

        def sort_query(query_attributes)
          query_attributes.each do |key, value|
            query_attributes[key] = sort_query(value) if value.is_a?(Hash)
          end
          query_attributes.sort.to_h
        end

        def query_subscriptions(app, query_attributes)
          # TODO: all of this can move to method in queue-bus to replace event_display_tuples
          if query_attributes
            app.subscription_matches(query_attributes)
          else
            app.send(:subscriptions).all
          end
        end
      end
    end
  end
end

locales_dir = File.expand_path("#{File.dirname(__FILE__)}/web/locales")

if Sidekiq::Web.respond_to?(:configure)
  # Sidekiq 7+. Sidekiq 8 requires name/tab/index and deprecates Sidekiq::Web.register.
  Sidekiq::Web.configure do |cfg|
    cfg.register(SidekiqBus::Server, name: 'sidekiq_bus', tab: 'Bus', index: 'bus')
    cfg.locales << locales_dir
  end
else
  # Sidekiq 6.5
  Sidekiq::Web.register SidekiqBus::Server
  Sidekiq::Web.locales << locales_dir
  Sidekiq::Web.tabs['Bus'] = 'bus'
end
