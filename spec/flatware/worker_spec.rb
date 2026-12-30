# frozen_string_literal: true

require 'spec_helper'
require 'timeout'

describe Flatware::Worker do
  let(:sink) { double Flatware::Sink::Server }
  let(:runner) { double 'Runner', run: nil }
  let(:sentinel) { instance_double(Flatware::Job, sentinel?: true) }

  context 'when a worker is started' do
    subject do
      described_class.new(1, runner, 'druby://test:12345')
    end

    before do
      allow(DRbObject).to receive(:new_with_uri).and_return(sink)
    end

    it 'exits when dispatch is done' do
      allow(sink).to receive(:ready).and_return(sentinel)
      subject.listen
    end

    context 'when we can not connect to the sink' do
      before do
        allow(sink).to receive(:ready).and_raise(DRb::DRbConnError)
      end

      it 'retries' do
        worker = subject
        expect do
          worker.listen
        end.to raise_error(DRb::DRbConnError)
        expect(sink).to have_received(:ready).exactly(10).times
      end
    end

    context 'when attempted job raises' do
      it 'marks the job as failed' do
        job = Flatware::Job.new
        allow(sink).to receive_messages(started: nil, finished: nil)
        allow(sink).to receive(:ready).and_return(job, sentinel)
        allow(runner).to receive(:run).and_raise(StandardError)
        subject.listen
        expect(sink).to have_received(:finished).with(
          have_attributes(failed?: true)
        )
      end
    end
  end

  describe '::spawn' do
    describe 'hooks' do
      let!(:hook_pipe) { IO.pipe }
      let(:before_fork_calls) { [] }
      let(:after_fork_call) do
        Timeout.timeout(3) { hook_pipe.first.read.split.map(&:to_i) }
      end

      after do
        Flatware.configuration.reset!
        hook_pipe.each do |io|
          io.close unless io.closed?
        end
        Process.waitall
      end

      it 'calls fork hooks' do
        allow(sink).to receive(:ready).and_return(sentinel)
        allow(DRbObject).to receive(:new_with_uri).and_return(sink)

        Flatware.configuration.before_fork do
          before_fork_calls << Process.pid
        end

        Flatware.configuration.after_fork do |n|
          hook_pipe.last.puts(n, Process.pid)
          hook_pipe.last.close
        end

        described_class.spawn(
          count: 1,
          runner: runner,
          sink: 'druby://test:12345'
        )
        hook_pipe.last.close

        expect(Timeout.timeout(3) { Process.wait2(after_fork_call.last) }.last).to be_success
        expect(before_fork_calls).to eq([Process.pid])
        expect(after_fork_call.first).to eq(0)
        expect(after_fork_call.last).not_to eq(Process.pid)
      end
    end
  end
end
