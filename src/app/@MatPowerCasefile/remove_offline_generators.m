function mpc = remove_offline_generators(mpc)
    % remove_offline_generators - Drop offline units and their cost rows.
    %
    %   mpc = mpc.remove_offline_generators()
    %
    %   Keeps the order of online generators and all original bus rows.
    %   A PV or reference bus losing its last generator becomes a PQ bus.
    %   If this removes the reference, choose a new one before solving.
    %
    % See also MatPowerCasefile.active_all_generators, idx_gen, idx_bus.

    [PQ, PV, REF, ~, BUS_I, BUS_TYPE] = idx_bus;
    [GEN_BUS, ~, ~, ~, ~, ~, ~, GEN_STATUS] = idx_gen;
    if isempty(mpc.gen)
        return
    end

    % MATPOWER treats both zero and negative status as offline. Capture
    % the original row count and bus IDs before applying the row mask.
    ng            = size(mpc.gen,1);
    idx_gen_on    = mpc.gen(:,GEN_STATUS) > 0;
    id_genbus     = mpc.gen(:,GEN_BUS);
    id_genbus_on  = id_genbus(idx_gen_on);
    id_genbus_off = id_genbus(~idx_gen_on);

    % A power-flow case can omit costs. Otherwise the first ng rows price
    % active generation (MW), and an optional second block prices reactive
    % generation (MVAr). Apply the same generator mask to each block.
    if ~isempty(mpc.gencost)
        if size(mpc.gencost,1) == ng
            mpc.gencost = mpc.gencost(idx_gen_on,:);
        elseif size(mpc.gencost,1) == 2*ng
            mpc.gencost = mpc.gencost([idx_gen_on;idx_gen_on],:);
        else
            error('baladin:cost', 'Expected one or two cost rows per generator.');
        end
    end
    mpc.gen = mpc.gen(idx_gen_on,:);

    % Several units can share a bus. Preserve voltage control while at
    % least one remains online. Match BUS_I explicitly because external
    % bus numbers may have gaps or appear in a different order from rows.
    id_pure_load  = unique(id_genbus_off(~ismember(id_genbus_off, id_genbus_on)));
    controlled = ismember(mpc.bus(:,BUS_TYPE),[PV REF]);
    mpc.bus(controlled & ismember(mpc.bus(:,BUS_I),id_pure_load), BUS_TYPE) = PQ;
end
