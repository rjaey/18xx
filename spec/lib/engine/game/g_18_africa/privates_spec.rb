# frozen_string_literal: true

require 'spec_helper'
require_relative 'spec_helpers'

module Engine
  module Game
    module G18Africa
      describe Game do
        include G18AfricaSpecHelpers

        let(:players) { %w[a b c] }
        let(:game) { Engine::Game::G18Africa::Game.new(players, id: seed_with('MF')) }
        let(:mf) { game.corporation_by_id('MF') }

        def give_private(sym, owner)
          company = game.company_by_id(sym)
          game.remove_card(company)
          company.owner = owner
          owner.companies << company
          company
        end

        describe 'Madianos Olive Groves' do
          it 'lets its owner take the Priority Deal at the start of a Stock Round' do
            reach_first_stock_round
            owner = game.players.last
            give_private('P6', owner)
            finish_first_stock_round
            process('pass', current) while game.round.is_a?(Engine::Round::Operating)
            play_concession_auction

            expect(game.round).to be_a(Engine::Round::Choices)
            process('choose', owner, choice: 'take')
            expect(game.round).to be_a(Engine::Round::Stock)
            expect(game.players.first).to eq(owner)
            expect(game.used_private_ability?('P6')).to be(true)
          end

          it 'cannot be used by a Company' do
            reach_first_stock_round
            give_private('P6', mf)
            expect(game.private_usable?(mf, 'P6')).to be(false)
          end
        end
      end
    end
  end
end
