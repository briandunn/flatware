# frozen_string_literal: true

require 'spec_helper'

describe Flatware do
  describe '#verbose=' do
    context 'when set to true' do
      it 'sets log level to debug' do
        described_class.verbose = true

        expect(described_class.logger.level)
          .to eq(Logger::DEBUG)
      end
    end

    context 'when set to false' do
      it 'sets log level to fatal' do
        described_class.verbose = false

        expect(described_class.logger.level)
          .to eq(Logger::FATAL)
      end
    end
  end
end
