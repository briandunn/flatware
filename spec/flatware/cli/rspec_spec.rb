# frozen_string_literal: true

require 'spec_helper'
require 'aruba/rspec'

describe Flatware::CLI, type: :aruba, exit_timeout: 10 do
  describe 'rspec' do
    subject(:command) do
      run_command_and_stop("flatware rspec #{arguments} -w 2", fail_on_error: false)
      last_command_started
    end

    let(:arguments) { '' }

    context 'with a failing example' do
      let(:arguments) { '-l' }

      before do
        write_file 'spec/spec_spec.rb', <<~RUBY
          describe "fail" do
          it { expect(true).to eq false }
          end
        RUBY
      end

      it 'reports the failure, expectation details, and backtrace' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          'F',
          '1 example, 1 failure',
          '# ./spec/spec_spec.rb:2:in',
          "block (2 levels) in <top (required)>'"
        )
        expect(command.output.lines.map(&:strip).join("\n")).to include(<<~OUTPUT)
          Failure/Error: it { expect(true).to eq false }

          expected: false
          got: true

          (compared using ==)
        OUTPUT
      end
    end

    context 'with shared examples' do
      before do
        write_file 'spec/spec_spec.rb', <<~RUBY
          class Rick
            def drunk?
              true
            end
          end

          class PickleRick < Rick
          end

          shared_examples_for Rick do
            it('drinks') { expect(subject).to be_drunk }
          end

          describe PickleRick do
            it_behaves_like Rick
          end
        RUBY
      end

      it 'runs the shared examples successfully' do
        expect(command.exit_status).to eq(0)
        expect(command.output).to include('1 example, 0 failures')
      end
    end

    context 'with deprecations in multiple spec files' do
      before do
        write_file 'spec/1_spec.rb', <<~RUBY
          describe 'some deprecations' do
            it { ''.stub(:foo) }
          end
        RUBY

        write_file 'spec/2_spec.rb', <<~RUBY
          describe 'other deprecations' do
            it { ''.should be_empty }
          end
        RUBY
      end

      it 'combines deprecations into a single summary' do
        expect(command.exit_status).to eq(0)
        expect(command.output.lines.map(&:strip).count('Deprecation Warnings:')).to eq(1)
        expect(command.output).to include(
          '2 deprecation warnings total',
          '2 examples, 0 failures'
        )
      end
    end

    context 'with an error outside of examples' do
      before do
        write_file 'spec/spec_spec.rb', <<~RUBY
          throw :a_fit
          describe 'fits' do
            it('already threw one')
          end
        RUBY
      end

      it 'reports the error and exits unsuccessfully' do
        expect(command.exit_status).to eq(1)
        expect(command.output).to include(
          'uncaught throw :a_fit',
          '0 examples, 0 failures, 1 error occurred outside of examples'
        )
      end
    end
  end
end
