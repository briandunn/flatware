require 'spec_helper'
require 'flatware/cucumber/formatters/console/summary'

describe Flatware::Cucumber::Formatters::Console::Summary do
  let(:summary) { described_class.new steps, scenarios, io, hooks: hooks }
  let(:io) { StringIO.new }
  let(:passed) do
    double(
      'passed step',
      status: :passed,
      failed?: false
    )
  end
  let(:failed) do
    double(
      'failed step',
      status: :failed,
      failed?: true,
      exception: exception,
      file_colon_line: 'features/failed.feature:3',
      name: 'failed'
    )
  end
  let(:failed2) do
    double(
      'failed step 2',
      status: :failed,
      failed?: true,
      exception: exception,
      file_colon_line: 'features/failed_2.feature:8',
      name: 'failed_2'
    )
  end

  let(:exception) do
    double(
      'Exception',
      backtrace: %w[backtrace],
      message: 'message',
      class: 'class'
    )
  end

  let(:steps) { [] }
  let(:scenarios) { [] }
  let(:hooks) { [] }

  before { summary.summarize }
  subject { io.tap(&:rewind).read.gsub(/\e[^m]+m/, '') }

  context 'with a passed scenario' do
    let(:scenarios) { [passed] }
    it { should include %[1 scenario (1 passed)] }
  end

  context 'with 2 failed scenarios' do
    let(:scenarios) { [failed, failed2] }
    it 'displays a list of failed scenarios' do
      should include 'Failing Scenarios:'
      should include 'features/failed.feature'
      should include 'features/failed_2.feature'
    end
  end

  context 'with one passed and one failed scenario' do
    let(:scenarios) { [passed, failed] }
    it 'displays the count' do
      should include %[2 scenarios (1 passed, 1 failed)]
    end
  end

  context 'with a passed step' do
    let(:steps) { [passed] }
    it 'displays the count' do
      should include %[1 step (1 passed)]
    end
  end

  context 'with a failed step' do
    let(:steps) { [failed] }
    it 'contains the backtrace' do
      should include 'backtrace'
    end
  end

  context 'with a failed hook' do
    let(:hooks) { [failed] }

    it 'prints the exception without adding to scenario or step counts' do
      should include('failed 1 hook', 'message', 'backtrace', '0 scenarios', '0 steps')
    end
  end
end
