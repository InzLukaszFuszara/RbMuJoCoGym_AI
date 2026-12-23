# frozen_string_literal: true

module RbMuJoCoGymAI
  # Funkcje MuJoCo wywoływane w każdym kroku. Wołane są bezpośrednio, z adresami modelu i stanu, bo ogólne wywołanie
  # przez MuJoCo::Native trwa kilka mikrosekund, czyli w małych modelach tyle co sam krok symulacji.
  #
  # @private
  module Engine
    FUNCTIONS = {
      step: [:mj_step, :void, %i[pointer pointer]],
      forward: [:mj_forward, :void, %i[pointer pointer]],
      rne_post_constraint: [:mj_rnePostConstraint, :void, %i[pointer pointer]],
      jac_site: [:mj_jacSite, :void, %i[pointer pointer pointer pointer int]],
      get_state: [:mj_getState, :void, %i[pointer pointer pointer int]],
      batch_data: [:mjb_getData, :void, %i[pointer int pointer]]
    }.freeze

    FUNCTIONS.each do |name, (symbol, result, arguments)|
      # Funkcja C jest szukana przy pierwszym użyciu, tak jak w rb_mujoco.
      define_singleton_method(name) do |*values|
        address = MuJoCo::Library.open(:mujoco).find_function(symbol.to_s)
        function = FFI::Function.new(result, arguments, address)
        # Alias na samą siebie wyłącza ostrzeżenie ruby -w o zmianie definicji.
        singleton_class.alias_method(name, name)
        define_singleton_method(name) { |*rest| function.call(*rest) }
        function.call(*values)
      end
    end
  end
end
