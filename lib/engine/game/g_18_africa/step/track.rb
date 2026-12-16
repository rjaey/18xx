# frozen_string_literal: true

require_relative '../../../step/track'

module Engine
  module Game
    module G18Africa
      module Step
        class Track < Engine::Step::Track
          HALTING_TILES = %w[3 7].freeze

          def round_state
            super.merge(last_laid_hex: nil, track_halted: false)
          end

          def setup
            super
            @round.last_laid_hex = nil
            @round.track_halted = false
          end

          def can_lay_tile?(entity)
            return false if @round.track_halted

            super
          end

          def available_hex(entity, hex)
            available = super
            return nil unless available
            return (hex == @round.last_laid_hex ? available : nil) if @round.upgraded_track
            return nil if @round.last_laid_hex && !continuation_edges(@round.last_laid_hex).key?(hex)
            return nil if !hex.tile.city_towns.empty? && hex.tile.color != :white &&
                          !home_hex_without_track?(entity, hex) && entity.trains.empty?

            available
          end

          def legal_tile_rotation?(entity, hex, tile)
            if !@round.upgraded_track && (last = @round.last_laid_hex)
              required = continuation_edges(last)[hex]
              return false unless required
              return false unless required.any? { |edge| tile.exits.include?(edge) }
            end

            old_tile = hex.tile
            return town_to_city_rotation?(hex, old_tile, tile) if @game.yellow_town_to_city_upgrade?(old_tile, tile)

            super
          end

          def track_upgrade?(from, to, hex)
            return false if @home_lay || home_tile_lay?(current_entity, hex, to)

            super
          end

          def process_lay_tile(action)
            entity = action.entity
            hex = action.hex
            tile = action.tile
            home_lay = home_tile_lay?(entity, hex, tile)
            reachable_before = reachable_cities(entity)
            had_town = !hex.tile.towns.empty?
            tile.rotate!(action.rotation)
            city_map = hex.city_map_for(tile)

            @home_lay = home_lay
            lay_tile_action(action)
            @home_lay = false
            @round.last_laid_hex = hex
            @game.remap_connected_cities(hex, city_map)
            @game.check_connection_bonus(entity, hex, town_upgrade: had_town && !tile.cities.empty?)

            @round.track_halted = halts?(entity, tile, reachable_before, home_lay)
            pass! if @round.track_halted || !can_lay_tile?(entity)
          end

          def update_token!(action, entity, tile, old_tile)
            super
            pending = @round.pending_tokens.select { |p| p[:hexes] == [action.hex] }
            return if pending.size < 2

            layer = entity.company? ? entity.owner : entity
            ordered = pending.each_with_index.sort_by do |p, index|
              [p[:entity] == layer ? 0 : 1, -p[:entity].share_price.price, index]
            end.map(&:first)
            @round.pending_tokens.reject! { |p| pending.include?(p) }
            @round.pending_tokens.concat(ordered)
          end

          private

          def home_tile_lay?(entity, hex, tile)
            return false unless home_hex_without_track?(entity, hex)

            hex.tile.color == :white || tile.name == '10'
          end

          def home_hex_without_track?(entity, hex)
            return false unless entity&.corporation?
            return false unless @round.num_laid_track.zero?
            return false unless hex.id == entity.coordinates

            hex.tile.paths.empty? && %i[white yellow].include?(hex.tile.color)
          end

          def halts?(entity, tile, reachable_before, home_lay)
            return false if tile.color != :yellow && !home_lay
            return true if HALTING_TILES.include?(tile.name)
            return true if !home_lay && !tile.cities.empty?

            !(reachable_cities(entity) - reachable_before).empty?
          end

          def reachable_cities(entity)
            @game.reachable_city_keys(entity, include_pending: false)
          end

          def continuation_edges(last_hex)
            result = Hash.new { |h, k| h[k] = [] }
            visited = [last_hex]
            queue = last_hex.tile.exits.map { |edge| [last_hex, edge] }
            until queue.empty?
              hex, edge = queue.shift
              neighbor = hex.neighbors[edge]
              next unless neighbor

              entry = hex.invert(edge)
              if gray_track?(neighbor)
                next if visited.include?(neighbor)

                visited << neighbor
                neighbor.tile.paths.select { |p| p.exits.include?(entry) }.each do |path|
                  (path.exits - [entry]).each { |exit| queue << [neighbor, exit] }
                end
              else
                result[neighbor] << entry
              end
            end
            result
          end

          def gray_track?(hex)
            hex.tile.color == :gray && hex.tile.city_towns.empty? && !hex.tile.paths.empty?
          end

          def town_to_city_rotation?(hex, old_tile, tile)
            return false unless tile.exits.all? { |edge| hex_neighbor_exists?(current_entity, hex, edge) }

            (old_tile.exits - tile.exits).empty?
          end

          def hex_neighbor_exists?(_entity, hex, edge)
            neighbor = hex.neighbors[edge]
            return false unless neighbor
            return true unless neighbor.tile.color == :gray

            neighbor.tile.exits.include?(hex.invert(edge))
          end
        end
      end
    end
  end
end
