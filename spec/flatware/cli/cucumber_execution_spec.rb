# frozen_string_literal: true

require 'spec_helper'
require 'aruba/rspec'

describe Flatware::CLI, type: :aruba, exit_timeout: 10 do
  describe 'cucumber execution' do
    subject(:command) do
      run_command_and_stop("flatware cucumber -w #{workers}", fail_on_error: false)
      last_command_started
    end

    let(:workers) { 2 }
    let(:step_definitions) do
      <<~RUBY
        Then('pass') {}
        Then('flunk') { raise 'hell' }
      RUBY
    end

    before do
      write_file 'features/step_definitions/steps.rb', step_definitions unless step_definitions.empty?
    end

    def write_feature(name, scenarios)
      write_file "features/#{name}.feature", "Feature: #{name}\n\n#{scenarios}"
    end

    context 'with passing scenarios' do
      before do
        write_feature 'first', "Scenario: First\n  Then pass\n"
        write_feature 'second', "Scenario: Second\n  Then pass\n"
      end

      it 'prints progress and summarizes passing scenarios and steps' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include(
          "..\n\n2 scenarios (2 passed)\n2 steps (2 passed)"
        )
      end
    end

    context 'with a failing step' do
      before do
        write_feature 'flunk', "Scenario: Failure output\n  Given flunk\n"
      end

      it 'prints the exception and backtrace and exits unsuccessfully' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          'hell',
          'features/step_definitions/steps.rb:2',
          "features/flunk.feature:4:in `flunk'",
          '1 scenario (1 failed)',
          '1 step (1 failed)'
        )
      end
    end

    context 'without a features directory' do
      let(:step_definitions) { '' }

      it 'explains that feature files are needed and exits unsuccessfully' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          'Please create some feature files in the features directory.'
        )
      end
    end

    context 'with failures in multiple feature files' do
      before do
        write_feature 'failing_feature_0', "Scenario: flunk\n  Given flunk\n"
        write_feature 'failing_feature_1', "Scenario: flunk\n  Given flunk\n"
      end

      it 'lists all failing scenarios in file order' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(<<~OUTPUT)
          Failing Scenarios:
          features/failing_feature_0.feature:3 # Scenario: flunk
          features/failing_feature_1.feature:3 # Scenario: flunk
        OUTPUT
      end
    end

    context 'with a scenario outline' do
      before do
        write_feature 'outline', <<~FEATURE
          Scenario Outline: Old McDonald
            Given <animal>
            When on his farm there was a <animal>
            Then there was a <sound> <sound> here and a <sound> <sound> there

          Examples:
            | animal | sound |
            | cow    | moo   |
            | flunk  | boom  |
        FEATURE
      end

      it 'reports progress and counts failed and undefined examples' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          'UUUFUU',
          '2 scenarios (1 failed, 1 undefined)',
          '6 steps (1 failed, 5 undefined)'
        )
      end
    end

    context 'with a background' do
      before do
        write_feature 'background', <<~FEATURE
          Background:
            Given some stuff

          Scenario: Count background steps
            Then there are two steps
        FEATURE
      end

      it 'includes background steps in the summary' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include(
          '1 scenario (1 undefined)',
          '2 steps (2 undefined)'
        )
      end
    end

    context 'with tables and empty cells in a scenario outline' do
      before do
        write_feature 'tables', <<~FEATURE
          Background:
            Given the kitchen is ready

          Scenario Outline: Sandwiches
            Given I want lunch
            Then we make the following <food_item>:
              | Peanut Butter | Jelly  |  | time  |
              | Tuna          | Tartar |  | stuff |

          Examples:
            | food_item  | extra |
            | sandwiches |       |
            | pancakes   |       |
        FEATURE
      end

      it 'runs every outline example and counts all background steps' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include(
          '2 scenarios (2 undefined)',
          '6 steps (6 undefined)'
        )
      end
    end

    context 'with several feature files on one worker' do
      let(:workers) { 1 }

      before do
        write_feature 'first', "Scenario: First\n  Then pass\n"
        write_feature 'second', "Scenario: Second\n  Then pass\n"
        write_feature 'third', "Scenario: Third\n  Then pass\n"
      end

      it 'runs every scenario exactly once across successive jobs' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include(
          '3 scenarios (3 passed)',
          '3 steps (3 passed)'
        )
      end
    end

    context 'with work for two workers' do
      let(:step_definitions) do
        <<~'RUBY'
          require 'timeout'

          Then 'wait for another worker' do
            File.write("worker_#{ENV.fetch('TEST_ENV_NUMBER')}", Process.pid.to_s)
            Timeout.timeout(3) do
              sleep 0.01 until Dir.glob('worker_*').size == 2
            end
          end
        RUBY
      end

      before do
        write_feature 'first', "Scenario: First\n  Then wait for another worker\n"
        write_feature 'second', "Scenario: Second\n  Then wait for another worker\n"
      end

      it 'executes scenarios concurrently in separate workers' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include(
          '2 scenarios (2 passed)',
          '2 steps (2 passed)'
        )
      end
    end

    context 'with failures in hooks' do
      let(:step_definitions) do
        <<~RUBY
          Then('pass') {}
          Before('@fail-before') { raise 'before hook failed' }
          After('@fail-after') { raise 'after hook failed' }
        RUBY
      end

      before do
        write_feature 'hooks', <<~FEATURE
          @fail-before
          Scenario: Before hook failure
            Then pass

          @fail-after
          Scenario: After hook failure
            Then pass

          @fail-before
          Scenario Outline: Before outline hook failure
            Then <action>

          Examples:
            | action |
            | pass   |

          @fail-after
          Scenario Outline: After outline hook failure
            Then <action>

          Examples:
            | action |
            | pass   |
        FEATURE
      end

      it 'prints hook exceptions and backtraces for scenarios and outlines' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          '4 scenarios (4 failed)',
          'before hook failed',
          'after hook failed',
          'features/step_definitions/steps.rb:2',
          'features/step_definitions/steps.rb:3'
        )
        expect(command.output).to include('4 steps (2 passed, 2 skipped)')
      end
    end

    context 'with a failing step and after hook' do
      let(:step_definitions) do
        <<~RUBY
          Then('flunk') { raise 'step failed' }
          After { raise 'after hook failed' }
        RUBY
      end

      before do
        write_feature 'step_and_hook', "Scenario: Both fail\n  Then flunk\n"
      end

      it 'prints both failures without counting the hook as a step' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          'step failed',
          'after hook failed',
          'features/step_definitions/steps.rb:1',
          'features/step_definitions/steps.rb:2',
          '1 scenario (1 failed)',
          '1 step (1 failed)'
        )
        expect(command.output.scan('step failed (RuntimeError)').size).to eq(1)
        expect(command.output.scan('after hook failed (RuntimeError)').size).to eq(1)
      end
    end
  end
end
