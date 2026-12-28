# frozen_string_literal: true

require 'spec_helper'

describe Flatware::Cucumber::Formatter do
  let(:configuration) { double('Configuration') }
  let(:handlers) { {} }
  let(:checkpoints) { [] }
  let(:sink) { double('Sink', progress: nil) }
  let(:exception) do
    RuntimeError.new('hook failed').tap do |error|
      error.set_backtrace(['features/support/hooks.rb:1'])
    end
  end
  let(:result) do
    instance_double(
      Cucumber::Core::Test::Result::Failed,
      to_sym: :failed,
      failed?: true,
      undefined?: false,
      exception: exception
    )
  end
  let(:event) do
    double(
      'TestStepFinished',
      result: result,
      test_step: double('TestStep', action_location: 'features/support/hooks.rb:1')
    )
  end

  before do
    allow(configuration).to receive(:on_event) do |name, &handler|
      handlers[name] = handler
    end
    allow(Flatware::Sink).to receive(:client).and_return(sink)
    allow(sink).to receive(:checkpoint) do |checkpoint|
      checkpoints << checkpoint
    end
    described_class.new(configuration)
  end

  def finish_step
    handlers.fetch(:test_step_finished).call(event)
  end

  def finish_run
    handlers.fetch(:test_run_finished).call
  end

  it 'serializes failed hooks without reporting step progress' do
    finish_step
    finish_run

    expect(checkpoints.first.steps).to be_empty
    expect(checkpoints.first.hooks).to contain_exactly(
      have_attributes(
        status: :failed,
        exception: have_attributes(
          message: 'hook failed',
          backtrace: ['features/support/hooks.rb:1']
        )
      )
    )
    expect(checkpoints.first.hooks.first.exception).to be_a(Flatware::SerializedException)
    expect(sink).not_to have_received(:progress)
  end

  it 'keeps failed Gherkin steps out of hook failures' do
    handlers.fetch(:step_activated).call(
      double('StepActivated', step_match: double(location: 'features/support/hooks.rb:1'))
    )
    finish_step
    finish_run

    expect(checkpoints.first.steps).to contain_exactly(have_attributes(status: :failed))
    expect(checkpoints.first.hooks).to be_empty
    expect(sink).to have_received(:progress).once
  end

  it 'does not repeat hook failures in later checkpoints' do
    finish_step
    finish_run
    finish_run

    expect(checkpoints.map { |checkpoint| checkpoint.hooks.size }).to eq([1, 0])
  end

  context 'with a passing hook' do
    let(:result) do
      instance_double(
        Cucumber::Core::Test::Result::Passed,
        failed?: false,
        undefined?: false
      )
    end

    it 'omits the hook from step progress and failures' do
      finish_step
      finish_run

      expect(checkpoints.first.steps).to be_empty
      expect(checkpoints.first.hooks).to be_empty
      expect(sink).not_to have_received(:progress)
    end
  end
end
