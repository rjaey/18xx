# frozen_string_literal: true

require 'spec_helper'
require_relative 'spec_helpers'

module Engine
  module Game
    module G18Africa
      describe Game do
        include G18AfricaSpecHelpers

        let(:players) { %w[a b c] }

        context 'with Marrakech-Fez (home D5)' do
          let(:game) { Engine::Game::G18Africa::Game.new(players, id: seed_with('MF')) }
          let(:mf) { game.corporation_by_id('MF') }

          before do
            reach_first_stock_round
            start_with_director(mf)
            finish_first_stock_round
          end

          it 'stops laying after connecting to a City' do
            lay(mf, 'D5', '115', [3])
            expect(step).not_to be_a(G18Africa::Step::Track)
          end

          it 'requires further yellow tiles to continue from the previous one' do
            lay(mf, 'D5', '115', [0])
            expect(step).to be_a(G18Africa::Step::Track)
            expect(step.available_hex(mf, game.hex_by_id('E6'))).to be_nil
            expect(step.available_hex(mf, game.hex_by_id('D7'))).to be_truthy

            lay(mf, 'D7', '9', [3, 0])
            expect(step).to be_a(G18Africa::Step::Track)
            expect(step.available_hex(mf, game.hex_by_id('D9'))).to be_truthy
          end

          it 'stops laying after a sharp curve' do
            lay(mf, 'D5', '115', [0])
            lay(mf, 'D7', '7', [3])
            expect(step).not_to be_a(G18Africa::Step::Track)
          end

          it 'allows at most four yellow tiles' do
            lay(mf, 'D5', '115', [0])
            lay(mf, 'D7', '9', [3, 0])
            lay(mf, 'D9', '9', [3, 0])
            lay(mf, 'D11', '9', [3, 0])
            expect(step).not_to be_a(G18Africa::Step::Track)
          end

          it 'lets a Company with a train upgrade a connected Town its train does not reach' do
            agadir = game.hex_by_id('C6')
            town = game.tiles.find { |t| t.name == '3' }
            rotation = (0..5).find do |r|
              town.rotate!(r)
              !town.exits.include?(agadir.invert(1))
            end
            town.rotate!(rotation)
            agadir.lay(town)
            lay(mf, 'D5', '115', [1])
            process('pass', current) while current == mf
            game.buy_train(mf, game.depot.upcoming.first, :free)
            advance until current == mf && step.is_a?(G18Africa::Step::Track)

            nodes = game.graph_for_entity(mf).connected_nodes(mf)
            expect(agadir.tile.towns.none? { |t| nodes[t] }).to be(true)
            expect(step.available_hex(mf, agadir)).to be_truthy
          end

          it 'does not let a Company without a train upgrade a City' do
            lay(mf, 'D5', '115', [0])
            process('pass', mf) while game.round.current_entity == mf
            advance until current == mf
            expect(step.available_hex(mf, game.hex_by_id('D5'))).to be_nil
          end
        end

        context 'with a Company at home on a pre-printed double City' do
          let(:game) { Engine::Game::G18Africa::Game.new(players, id: seed_with('CSAR')) }
          let(:csar) { game.corporation_by_id('CSAR') }

          before do
            reach_first_stock_round
            start_with_director(csar)
            finish_first_stock_round
            process('pass', current) until current == csar
          end

          it 'may lay #10 as its first lay and continue with yellow tiles' do
            lay(csar, 'M32', '10', [])
            if step.is_a?(Engine::Step::HomeToken)
              city = game.hex_by_id('M32').tile.cities.first
              process('place_token', csar, city: city.id, slot: 0, tokener: csar.id)
            end
            expect(step).to be_a(G18Africa::Step::Track)
            expect(step.get_tile_lay(csar)[:lay]).to be(true)
          end
        end

        %w[COR CNR CSAR NZA].each do |id|
          context "with #{id} at home on a pre-printed double City without a train" do
            let(:game) { Engine::Game::G18Africa::Game.new(players, id: seed_with(id)) }
            let(:corporation) { game.corporation_by_id(id) }

            it 'offers the home hex for #10 in its first Operating Round' do
              reach_first_stock_round
              start_with_director(corporation, funds: 0)
              finish_first_stock_round
              process('pass', current) until current == corporation

              hex = game.hex_by_id(corporation.coordinates)
              expect(corporation.trains).to be_empty
              expect(step.available_hex(corporation, hex)).to be_truthy
              expect(step.upgradeable_tiles(corporation, hex).map(&:name)).to include('10')
            end
          end
        end

        describe 'Town to City upgrades' do
          let(:game) { Engine::Game::G18Africa::Game.new(players, id: 1) }

          it 'allows yellow single Town tiles to become green City tiles' do
            town = game.tiles.find { |t| t.name == '58' }
            city = game.tiles.find { |t| t.name == '12' }
            double_town = game.tiles.find { |t| t.name == '1' }
            expect(game.yellow_town_to_city_upgrade?(town, city)).to be(true)
            expect(game.upgrades_to?(town, city)).to be(true)
            expect(game.yellow_town_to_city_upgrade?(double_town, city)).to be(false)
          end
        end
      end
    end
  end
end
