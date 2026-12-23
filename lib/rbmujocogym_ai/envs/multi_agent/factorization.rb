# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Element robota: staw z jego obserwacjami i akcją albo wielkość wspólna dla wszystkich agentów.
    #
    # action to numer akcji środowiska, a bodies to numery części ciała po obu stronach stawu. sources wskazuje, skąd
    # pochodzi obserwacja każdej kategorii: { qpos: [indeksy], fingertip_dist: ->(simulation) { [liczby] } }.
    # Ujemny indeks liczy się od końca.
    Node = Struct.new(:label, :action, :bodies, :sources, keyword_init: true) do
      # Staw o jednym stopniu swobody: ten sam indeks w qpos, qvel i qfrc_actuator.
      def self.joint(label, index, action, bodies: [], **sources)
        new(label: label, action: action, bodies: bodies,
            sources: { qpos: [index], qvel: [index], qfrc_actuator: [index], **sources })
      end

      # Wielkość widoczna dla wszystkich, bez akcji.
      def self.global(label, **sources) = new(label: label, action: nil, bodies: [], sources: sources)
    end

    # Podział robota między agentów.
    #
    # * agents – tablica agentów, z których każdy jest tablicą elementów Node,
    # * edges – tablice sąsiadujących ze sobą elementów,
    # * globals – elementy, które widzą wszyscy agenci.
    Factorization = Struct.new(:agents, :edges, :globals, keyword_init: true) do
      # Elementy w odległości 0, 1, ..., depth od agenta. Każda grupa jest uporządkowana według nazw.
      def neighborhood(agent, depth)
        explored = agents.fetch(agent)
        groups = [explored]
        depth.times do
          near = edges.select { |edge| edge.any? { |node| member?(groups.last, node) } }
          groups << near.flatten(1).uniq(&:label).reject { |node| member?(explored, node) }
          explored += groups.last
        end
        groups.map { |nodes| nodes.sort_by(&:label) }
      end

      private

      def member?(nodes, node) = nodes.any? { |other| other.label == node.label }
    end
  end
end
