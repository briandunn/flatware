require 'spec_helper'
require 'flatware/rspec/marshalable/summary_notification'

describe Flatware::RSpec::Marshalable::SummaryNotification do
  let(:first_args) { [1, [], [], [], 0.2, 6] }
  let(:next_args) { [2, [], [], [], 0.3, 6] }

  it 'can be added together (duration and load_time handled with #max)' do
    expected_result = {
      duration: 2,
      examples: [],
      failed_examples: [],
      pending_examples: [],
      load_time: 0.3,
      errors_outside_of_examples_count: 12
    }

    summary1 = described_class.new(*first_args)
    summary2 = described_class.new(*next_args)
    result = summary1 + summary2

    expect(result.to_h).to eq(expected_result)
  end

  it 'plays nice with the rspec formatting stuff' do
    notification = RSpec::Core::Notifications::SummaryNotification.new(*first_args)
    summary = described_class.from_rspec(notification)
    expect(summary.fully_formatted).to include('Finished')
  end
end
