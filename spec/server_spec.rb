# frozen_string_literal: true

require 'spec_helper'
require 'rack'
require 'rack/mock'

describe SidekiqBus::Server do
  let(:web) { Sidekiq::Web.new }
  # Shared across requests so Sidekiq's CSRF token survives from GET to POST.
  let(:session) { {} }
  let(:app) do
    lambda do |env|
      env['rack.session'] = session
      web.call(env)
    end
  end
  let(:browser) { Rack::MockRequest.new(app) }
  let(:same_origin) { { 'HTTP_ORIGIN' => 'http://example.org', 'HTTP_SEC_FETCH_SITE' => 'same-origin' } }

  it 'renders the Bus page' do
    expect(browser.get('/bus').status).to eq(200)
  end

  it 'reads the query param' do
    response = browser.get("/bus?query=#{Rack::Utils.escape('bus_event_type: findme')}")

    expect(response.status).to eq(200)
    expect(response.body).to include('bus_event_type: findme')
  end

  it 'unsubscribes the named app' do
    QueueBus::Application.new('some_app').subscribe(test_list(test_sub('event_one')))
    expect(QueueBus::Application.all.map(&:app_key)).to include('some_app')

    page = browser.get('/bus', same_origin).body
    token = page[/name=['"]authenticity_token['"] value=['"]([^'"]+)['"]/, 1]

    browser.post('/bus/unsubscribe', same_origin.merge(params: { name: 'some_app', authenticity_token: token }))

    expect(QueueBus::Application.all.map(&:app_key)).not_to include('some_app')
  end

  describe 'unsubscribing an unregistered name' do
    def post_unsubscribe(name)
      QueueBus::Application.new('some_app').subscribe(test_list(test_sub('event_one')))
      page = browser.get('/bus', same_origin).body
      token = page[/name=['"]authenticity_token['"] value=['"]([^'"]+)['"]/, 1]
      browser.post('/bus/unsubscribe', same_origin.merge(params: { name: name, authenticity_token: token }))
    end

    it 'returns 404 and leaves registered apps alone' do
      expect(post_unsubscribe('not_an_app').status).to eq(404)
      expect(QueueBus::Application.all.map(&:app_key)).to include('some_app')
    end

    it 'returns 404 when no name is given' do
      expect(post_unsubscribe('').status).to eq(404)
      expect(QueueBus::Application.all.map(&:app_key)).to include('some_app')
    end
  end
end
