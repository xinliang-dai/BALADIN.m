function id_core_bus = find_core_bus(obj,i)
    % find_core_bus - Return the parent bus numbers owned by one region.
    %
    %   id_core_bus = obj.find_core_bus(i)
    %
    %   i is a region number in BUS_AREA. The output is a column vector
    %   in parent bus row order. Each region enforces power balance at
    %   its core buses and uses neighboring bus copies for tie-line flows.
    %   In the local case these buses occupy rows 1:numel(id_core_bus).
    %
    % See also splitMPC.find_branch, splitMPC.find_gen, idx_bus.

    [~, ~, ~, ~, BUS_I, ~, ~, ~, ~, ~, BUS_AREA] = idx_bus;

    % Buses in a region need not occupy consecutive rows. Select all
    % matching rows, then read the numbers used by GEN_BUS and the lines.
    idx         = obj.bus(:,BUS_AREA)==i;
    id_core_bus = obj.bus(idx,BUS_I);
end
