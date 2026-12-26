require 'spec_helper'
require 'flatware/cucumber/formatters/console/summary'

describe Flatware::Cucumber::Formatters::Console::Summary do
  subject { io.tap(&:rewind).read.gsub(/\e[^m]+m/, '') }

  let(:summary) { described_class.new steps, scenarios, io }
  let(:io) { StringIO.new }
  let(:passed) do
    double(
      'passed step',
      status: :passed,
      failed?: false,
      failed_outside_step?: false
    )
  end
  let(:failed) do
    double(
      'failed step',
      status: :failed,
      failed?: true,
      exception: exception,
      file_colon_line: 'features/failed.feature:3',
      name: 'failed',
      failed_outside_step?: false
    )
  end
  let(:failed2) do
    double(
      'failed step 2',
      status: :failed,
      failed?: true,
      exception: exception,
      file_colon_line: 'features/failed_2.feature:8',
      name: 'failed_2',
      failed_outside_step?: false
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

  before { summary.summarize }

  context 'with a passed scenario' do
    let(:scenarios) { [passed] }

    it { is_expected.to include %[1 scenario (1 passed)] }
  end

  context 'with 2 failed scenarios' do
    let(:scenarios) { [failed, failed2] }

    it 'displays a list of failed scenarios' do
      expect(subject).to include 'Failing Scenarios:'
      expect(subject).to include 'features/failed.feature'
      expect(subject).to include 'features/failed_2.feature'
    end
  end

  context 'with one passed and one failed scenario' do
    let(:scenarios) { [passed, failed] }

    it 'displays the count' do
      expect(subject).to include %[2 scenarios (1 passed, 1 failed)]
    end
  end

  context 'with a passed step' do
    let(:steps) { [passed] }

    it 'displays the count' do
      expect(subject).to include %[1 step (1 passed)]
    end
  end

  context 'with a failed step' do
    let(:steps) { [failed] }

    it 'contains the backtrace' do
      expect(subject).to include 'backtrace'
    end
  end
end
