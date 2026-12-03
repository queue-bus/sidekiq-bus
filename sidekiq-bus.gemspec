# -*- encoding: utf-8 -*-
$:.push File.expand_path("../lib", __FILE__)
require "sidekiq_bus/version"

Gem::Specification.new do |s|
  s.name        = "sidekiq-bus"
  s.version     = SidekiqBus::VERSION
  s.authors     = ["Brian Leonard"]
  s.email       = ["brian@bleonard.com"]
  s.homepage    = "https://github.com/queue-bus/sidekiq-bus"
  s.summary     = %q{A simple event bus on top of Sidekiq}
  s.description = %q{A simple event bus on top of Sidekiq. Publish and subscribe to events as they occur through a queue.}

  s.files         = `git ls-files`.split("\n")
  s.test_files    = `git ls-files -- {test,spec,features}/*`.split("\n")
  s.executables   = `git ls-files -- bin/*`.split("\n").map{ |f| File.basename(f) }
  s.require_paths = ["lib"]

  s.required_ruby_version = '>= 3.1'

  s.add_dependency('queue-bus', ['>= 0.13.6', '< 1'])
  s.add_dependency('redis', ['>= 4.0', '< 6.0'])
  s.add_dependency('sidekiq', ['>= 6.5', '< 9.0'])
  # sidekiq/web needs base64 (no longer a default gem as of Ruby 3.4) and, on Sidekiq 6.5,
  # logger (no longer a default gem as of Ruby 4.0).
  s.add_dependency('base64')
  s.add_dependency('logger')

  s.add_development_dependency("rspec")
  s.add_development_dependency("sidekiq-scheduler")
  s.add_development_dependency("pry")
  s.add_development_dependency("timecop")
  s.add_development_dependency("json_pure")
  s.add_development_dependency("rubocop")
end
