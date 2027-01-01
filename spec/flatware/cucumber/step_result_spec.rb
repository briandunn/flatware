require 'spec_helper'

describe Flatware::Cucumber::StepResult do
  context 'with an exception' do
    subject { described_class.new(status, exception) }

    let(:status) { :failed }
    let(:exception) { Exception.new }

    it 'can be serialized' do
      expect { Marshal.load(Marshal.dump(subject)) }.not_to raise_error
    end
  end
end
