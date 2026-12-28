# frozen_string_literal: true

require 'spec_helper'
require 'aruba/rspec'

describe Flatware::CLI, type: :aruba, exit_timeout: 10 do
  describe 'cucumber' do
    subject(:command) do
      run_command_and_stop("flatware cucumber #{arguments} -w 2", fail_on_error: false)
      last_command_started
    end

    before do
      write_file 'features/tagged.feature', <<~FEATURE
        Feature: Tagged scenarios

          @wip
          Scenario: Work in progress
            Given an undefined step
      FEATURE
    end

    context 'with cucumber options' do
      let(:arguments) { "-t 'not @wip'" }

      it 'passes tag filters through to cucumber' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include("0 scenarios\n0 steps")
      end
    end

    context 'with flatware and cucumber options' do
      let(:arguments) { "-l -t 'not @wip'" }

      it 'enables logging and passes tag filters through to cucumber' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include("0 scenarios\n0 steps")
        expect(command.output).to include('flatware sink')
      end
    end

    context 'with invalid cucumber options' do
      let(:arguments) { '--foo bar' }

      it 'reports the invalid option and exits unsuccessfully' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include('invalid option: --foo')
      end
    end
  end
end
