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

        def start_mf
          reach_first_stock_round
          start_with_director(mf)
          finish_first_stock_round
        end

        def lay_marrakech_towards_casablanca
          lay(mf, 'D5', '115', [3])
        end

        def pass_until(step_class)
          process('pass', current) until step.is_a?(step_class)
        end

        def second_operating_round?
          game.round.operating? && game.turn == 1 && game.round.round_num == 2
        end

        def run_marrakech_casablanca(train)
          pass_until(Engine::Step::Route)
          process('run_routes', mf, routes: [{ 'train' => train.id, 'connections' => [%w[D5 D3]] }])
        end

        it 'lists the Transcontinental Routes in a map legend' do
          _props, header, *rows = game.transcontinental_legend('black', nil, 'green', nil, nil, nil)
          expect(header.first[:text]).to eq('Transcontinental Routes')
          expect(rows.map { |r| r.map { |cell| cell[:text] } }).to eq([
            ['Cairo (N7) ⟷ Cape Town (K36)', '£80'],
            ['Dakar (B11) ⟷ Dar es Salaam (P23)', '£100'],
          ])
        end

        describe 'running trains' do
          before do
            start_mf
            lay_marrakech_towards_casablanca
            pass_until(Engine::Step::BuyTrain)
            @train = game.depot.depot_trains.first
            process('buy_train', mf, train: @train.id, price: @train.price)
          end

          it 'values a Variable City by the best Non-Variable City on the route' do
            process('pass', mf)
            advance until current == mf && second_operating_round?
            run_marrakech_casablanca(@train)
            expect(step.total_revenue).to eq(60)
          end

          it 'explains the value of each stop in the log' do
            process('pass', mf)
            advance until current == mf && second_operating_round?
            run_marrakech_casablanca(@train)
            expect(game.log.map(&:message)).to include(
              'MF runs a 2 train for £60: D5-D3: Marrakech £20, Casablanca £40 (Marrakech £20 + £20)'
            )
          end
        end
      end
    end
  end
end
