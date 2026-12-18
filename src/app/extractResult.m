classdef extractResult
    % extractResult - Read a solved MATPOWER case in regional model units.
    %
    %   result = extractResult(mpc)
    %
    %   Va is in radians. Vm, Pg and Qg are per unit in the input case's
    %   bus and generator row order. For run_distopf, iter counts outer
    %   evaluations and et is the timed regional and coordinator work.
    %
    % See also run_distopf, MatPowerCasefile.run_opf_matpower, runpf.

    properties
        success
        et
        iter
        Va
        Vm
        Pg
        Qg
    end

    methods
        function obj = extractResult(mpc)
            % Both PF and OPF return the solved bus and generator tables.
            % MATPOWER restores the caller's row order in these tables.
            % Its internal optimization vector may use a different order.
            obj.success = mpc.success;
            obj.et      = mpc.et;
            [~,~,~,~,~,~,~,~,~,~,~,VM,VA] = idx_bus;
            [~,PG,QG] = idx_gen;
            obj.Va = mpc.bus(:,VA) * (pi/180);
            obj.Vm = mpc.bus(:,VM);
            obj.Pg = mpc.gen(:,PG) / mpc.baseMVA;
            obj.Qg = mpc.gen(:,QG) / mpc.baseMVA;

            % MIPS stores its iteration count in the solver output.
            % A regular power flow reports the count at the top level.
            % run_distopf removes both fields from reused MATPOWER cases
            % and records the outer evaluations in its own summary.
            if isfield(mpc,'raw') && isfield(mpc.raw,'output') && ...
                    isfield(mpc.raw.output,'iterations')
                obj.iter = mpc.raw.output.iterations;
            elseif isfield(mpc,'iterations')
                obj.iter = mpc.iterations;
            elseif isfield(mpc,'baladin') && isfield(mpc.baladin,'iterations')
                obj.iter = mpc.baladin.iterations;
            end
        end
    end
end
