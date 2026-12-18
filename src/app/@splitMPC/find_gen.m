function id_gen = find_gen(obj,id_bus)
    % find_gen - Find all generator rows attached to a set of buses.
    %
    %   id_gen = obj.find_gen(id_bus)
    %
    %   id_bus contains the region's core bus numbers in the parent case.
    %   id_gen indexes rows of obj.gen in their original order. It is
    %   empty for a region without generation. All supplied rows are
    %   considered, including any offline units. For example, the second
    %   generator at a bus has its own row and its own cost coefficients.
    %
    % See also splitMPC.find_core_bus, splitMPC.create_local_mpc, idx_gen.

    GEN_BUS = idx_gen;

    % Test each generator row so multiple units at one bus keep separate
    % outputs and costs. Using only core buses assigns each unit once,
    % even when its bus appears as a copy in a neighboring region. The
    % same indices scatter regional Pg and Qg back into the parent gen.
    id_gen = find(ismember(obj.gen(:,GEN_BUS),id_bus));
end
