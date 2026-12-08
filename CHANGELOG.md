# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [4.0.1] - 2026-12-08

### Changed
- Gem now packages only runtime files (`lib/`, license, readme, changelog).

## [4.0.0] - 2026-12-03

### Added
- Sidekiq 6.5 support (dependency is now `>= 6.5, < 9.0`).
- `SidekiqBus.redis_handler` is now optional. When unset, SidekiqBus uses `Sidekiq.redis`, adding back the
  redis-rb `sadd?` helper that queue-bus needs on Sidekiq 7+. Setting a handler still works as before, and
  `SidekiqBus.redis_handler=` now accepts `nil` to clear it.
- `SidekiqBus.redis_handler` reader.
- Heartbeat uses Sidekiq Enterprise periodic jobs when Sidekiq Enterprise is loaded, and sidekiq-scheduler otherwise.
- Appraisal matrix (Sidekiq 6.5 / 7 / 8 x json 2 / 3) and rubocop configuration.
- README: requirements, heartbeat, web UI authentication guidance, Sidekiq 7 queue weighting, local-mode details.

### Changed
- [BREAKING] `sidekiq-scheduler` is no longer a runtime dependency. If you use `QueueBus.heartbeat!` without
  Sidekiq Enterprise, add `sidekiq-scheduler` (`>= 5.0`) to your Gemfile; SidekiqBus raises if it is missing.
- [BREAKING] Requires Ruby `>= 3.1`.
- [BREAKING] Requires queue-bus `>= 0.13.6`.
- [BREAKING] `POST /bus/unsubscribe` now returns 404 unless the name is a registered bus application.
- Adds `base64` and `logger` as dependencies (no longer default gems on newer Rubies).
- Includes `Sidekiq::Job` instead of the deprecated `Sidekiq::Worker` alias.
- Upgrading an app that used sidekiq-scheduler for the heartbeat and now runs Sidekiq Enterprise: the heartbeat
  is registered as an Enterprise periodic job, but the old `sidekiqbus_heartbeat` entry persists in Redis and can
  keep firing alongside it (the heartbeat's lock prevents duplicate publishes). Remove it once with
  `Sidekiq.remove_schedule('sidekiqbus_heartbeat')` and drop `sidekiq-scheduler` from your Gemfile.
- Web UI reads the search query from `request.params`, and falls back to the Sidekiq 6.5 registration API when
  `Sidekiq::Web.configure` is unavailable.
- Code style cleanup to satisfy rubocop; no behavior change.

### Upgrading from 3.0.x
Nothing is required if you already set `SidekiqBus.redis_handler`, run Sidekiq Enterprise, or don't call
`QueueBus.heartbeat!`. Otherwise add `sidekiq-scheduler` to your Gemfile. You may now drop `redis_handler` and let
SidekiqBus use `Sidekiq.redis`, provided queue-bus data lives in the same Redis database as Sidekiq.

## [3.0.0] - 2026-06-05

### Changed
- [BREAKING] Sidekiq dependency now allows Sidekiq 8.X (still supports 7.3+).
- [BREAKING] SidekiqScheduler dependency now allows 6.X to support Sidekiq 8.
- Web UI registration migrated to Sidekiq::Web.configure block with explicit
  name:, tab:, and index: keyword arguments, which are required by Sidekiq 8.
  The same syntax is forward-compatible with Sidekiq 7.

## [2.0.0] - 2025-06-25

### Fixed 
- Properly installs the QueueBus heartbeat when SidekiqSchedule is not run in dynamic mode. 

## [2.0.0] - 2025-06-17

- [BREAKING] Sidekiq major version now targets 7.X
- [BREAKING] SidekiqScheduler major version now targets 5.X to support Sidekiq 7
- [BREAKING] SidekiqBus must now be configured with a Redis pool. See the README for more details.
- [Development] Discontinues use of FakeRedis in favor of real Redis for testing.

## [1.1.0] - 2025-05-13

### Changed
- [Development] Target supported Ruby version 3.2.6

### Fixed
- Modifies allowed Sidekiq versions to allow Sidekiq 6 upgrade. 1.0.0 made the requisite code changes but did not modify the gemspec properly.

## [1.0.0] - 2025-05-13

### Changed
- [BREAKING] Updated sidekiq-scheduler to 4.0.3. This adds support for Redis 5 and Sidekiq 6, but removes support for Redis < 4.2 and Sidekiq < 4.X. The dropped versions are long out of support; please use this release to facilitate an update.

## [0.9.0] - 2019-12-03

### Added
- Tab in sidekiq web ui for bus info

### [0.8.2] - 2019-08-06

### Fixed
- Schedule now uses cron format to schedule heartbeat. The "every: 1min" format was causing multiple heartbeats to fire in the same minute if there were multiple sidekiq processes with the dynamic setting turned off (which is default).

### [0.8.1] - 2019-08-05

### Fixed
- Schedule is now setup correctly for dyanmic schedules and non-dynamic

## [0.8.0] - 2019-07-31

### Added
- Adds sidekiq-scheduler as a dependency
- Sets up the schedule of heartbeats within the adapter.

## [0.7.0] - 2019-07-29

### Changed
- Increased the minimum version of queue-bus
- If the adapter is already set, will not warn instead of error.

## [0.6.1] - 2019-06-17
### Changed

 - Upper limit of sidekiq version was expanded to include all minor versions of sidekiq.
