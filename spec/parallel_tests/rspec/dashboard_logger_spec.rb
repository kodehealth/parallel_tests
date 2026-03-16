# frozen_string_literal: true
require 'json'
require 'spec_helper'
require 'parallel_tests/rspec/dashboard_logger'

RSpec.describe ParallelTests::RSpec::DashboardLogger do
  around do |example|
    Tempfile.open('dashboard-events') do |file|
      @event_file = file.path
      ENV['PARALLEL_TESTS_DASHBOARD_EVENT_LOG'] = @event_file
      example.run
    ensure
      ENV.delete('PARALLEL_TESTS_DASHBOARD_EVENT_LOG')
    end
  end

  let(:logger) { described_class.new(StringIO.new) }
  let(:example_notification) { double(example: double(full_description: 'Foo foo')) }

  it 'can be required directly by rspec formatter loading' do
    command = [
      RbConfig.ruby,
      '-rrspec/core',
      '-I', File.expand_path('../../../lib', __dir__),
      '-e', "require 'parallel_tests/rspec/dashboard_logger'; puts ParallelTests::RSpec::DashboardLogger.name"
    ]

    output = IO.popen(command, err: [:child, :out], &:read)

    expect($?.success?).to eq(true), output
    expect(output).to include('ParallelTests::RSpec::DashboardLogger')
  end

  it 'writes json events for rspec notifications' do
    logger.start(double(count: 3))
    logger.example_started(example_notification)
    logger.example_passed(example_notification)
    logger.close

    expect(File.readlines(@event_file).map { |line| JSON.parse(line) }).to eq(
      [
        { 'event' => 'start', 'total' => 3 },
        { 'event' => 'example_started', 'example' => 'Foo foo' },
        { 'event' => 'example_passed', 'example' => 'Foo foo' }
      ]
    )
  end

  it 'requires an event file path' do
    ENV.delete('PARALLEL_TESTS_DASHBOARD_EVENT_LOG')

    expect do
      described_class.new(StringIO.new)
    end.to raise_error(RuntimeError, /PARALLEL_TESTS_DASHBOARD_EVENT_LOG/)
  end
end
