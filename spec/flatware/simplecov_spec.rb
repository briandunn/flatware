# frozen_string_literal: true

require 'spec_helper'
require 'flatware/simplecov'

describe Flatware::SimpleCovAdapter do
  it 'is the adapter SimpleCov uses' do
    expect(SimpleCov::ParallelAdapters.current).to be described_class
  end

  it 'picks the parent process to write the report' do
    worker = fork { exit! described_class.first_worker? }
    _pid, status = Process.wait2 worker

    expect(described_class).to be_first_worker
    expect(status).to_not be_success
  end
end
