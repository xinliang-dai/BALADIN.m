classdef MatPowerCasefile
    % MatPowerCasefile - Store MATPOWER network data for regional models.
    %
    %   mpc = MatPowerCasefile('case9')
    %   mpc = MatPowerCasefile('case9', new_baseMVA)
    %   mpc = MatPowerCasefile(internal_case)
    %
    %   A case name loads and converts the network to MATPOWER internal
    %   numbering. MATPOWER removes out-of-service rows in this form.
    %   A struct is copied as supplied. For a network with offline rows,
    %   convert the full struct with ext2int before splitting. The matrix
    %   method external_to_internal only renumbers the rows you give it.
    %
    %   The bus table stores voltage angle in degrees and magnitude in
    %   per unit. Generator powers and loads are in MW and MVAr. The
    %   rectangular solver converts to per unit on the common baseMVA.
    %
    %   This is a value class. Keep the returned object after each change.
    %     mpc = MatPowerCasefile('case9');
    %     mpc = mpc.assign_bus_area([1 2 1 1 1 1 2 2 2]');
    %     mpc = mpc.flat_start('unit');
    %     Ybus = mpc.create_admittance_matrix();
    %
    %   Saved assignments follow the rows of the original bus table.
    %   Load the struct to inspect those rows before ext2int filtering.
    %     mpc = MatPowerCasefile(loadcase('case1354pegase'));
    %     mpc = mpc.assign_bus_area('case1354pegase.csv',10);
    %
    % See also splitMPC, MatPowerCasefile.assign_bus_area, loadcase, ext2int.

    properties
        version   = '2'
        baseMVA    % Common power base for per-unit calculations
        bus        % Bus rows, including area and voltage limits
        gen        % Generator dispatch, machine bases, status and bounds
        branch     % Line and transformer parameters, limits and endpoints
        gencost    % Active costs in generator order, then optional Q costs
        bus_name   % Optional labels in the same row order as bus
        result     % extractResult from the most recent MATPOWER solve
        i2e        % Parent bus ID for each locally numbered bus
        e2i        % Local row for each parent bus ID, zero for missing IDs
        type    char {mustBeMember(type,{'transmission','distribution'})} = 'transmission'
    end

    methods (Static)
        function filename = partition_file(name)
            % partition_file - Locate the CSV for a MATPOWER case.
            %   MatPowerCasefile.partition_file('case118')
            %   An explicit path is relative to the caller's working folder.
            [parent,~,ext] = fileparts(name);
            if strlength(parent) > 0
                filename = name;
                return
            end
            % Resolve the data folder from src/app/@MatPowerCasefile.
            src = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            folder = fullfile(src,'data','partitions');
            if strlength(ext) == 0
                name = [char(name) '.csv'];
            end
            filename = fullfile(folder,name);
        end

        function [region,source,ties] = named_partition(name,nb,count)
            % named_partition - Select a default example or an explicit count.
            %   Omission leaves unlisted cases on their own BUS_AREA column.
            %   Only a bare case name identifies the original bus row order.
            region = [];
            source = '';
            ties = [];
            if isstring(name) && isscalar(name), name = char(name); end
            if ~ischar(name) || ~isvarname(name)
                if nargin < 3, return; end
                error('baladin:region','Use a case name with a region count. For a case struct, supply bus labels.');
            end

            % A count selects a recorded assignment, including unsuccessful
            % trials. Only an omitted count requests the named example.
            if nargin < 3
                count = example_count(name);
                if isempty(count), return; end
            end
            source = [name '.csv'];
            [region,ties] = MatPowerCasefile.read_partition(source,nb,count);
        end

        function [region,ties] = read_partition(name,nb,count)
            % read_partition - Read labels in input bus row order.
            %   [region,ties] = MatPowerCasefile.read_partition('case118',118,5)
            %   Omit count only for a file containing a single assignment.
            %   Read before ext2int filters buses. Labels index rows even
            %   when the bus numbers have gaps or appear out of order.
            %
            % See also MatPowerCasefile.partition_file, MatPowerCasefile.assign_bus_area.

            file = MatPowerCasefile.partition_file(name);
            [~,~,ext] = fileparts(file);
            if ~strcmpi(ext,'.csv') || ~isfile(file)
                error('baladin:region','Expected a partition CSV for %s.',name);
            end
            data = readmatrix(file);
            if size(data,2) ~= nb+2
                error('baladin:region','Expected two counts and %d bus labels in %s.',nb,name);
            end
            if nargin == 3
                data = select_count(data,count,name);
            elseif ~isrow(data)
                error('baladin:region','Select a region count for %s. Available counts: %s.',name,num2str(data(:,1)'));
            end

            ties = data(2);
            region = data(3:end)';
            if ~isfinite(ties) || ties < 0 || ties ~= fix(ties)
                error('baladin:region','Invalid tie-line count in %s.',name);
            end
            labels = unique(region);
            if data(1) < 2 || numel(labels) ~= data(1) || ~isequal(labels,(1:numel(labels))')
                error('baladin:region','Region labels disagree with the count in %s.',name);
            end
        end
    end

    methods
        function obj = MatPowerCasefile(casefile,new_baseMVA,~,~,~)
            % MatPowerCasefile - Load a network or copy an existing case.
            %   Empty construction is used to allocate the regional cases.
            %   A scalar second argument converts branch per-unit values
            %   to a common power base before assembling a larger network.
            if nargin>0
                if isstruct(casefile) || isa(casefile, 'MatPowerCasefile')
                    mpc = casefile;
                elseif ischar(casefile) || (isstring(casefile) && isscalar(casefile))
                    mpc = ext2int(loadcase(char(casefile)));
                else
                    error('baladin:caseData', 'Supply a case name, a case struct or a MatPowerCasefile.');
                end
                % MBASE describes an individual machine. Preserve it even
                % if the system base used for network equations changes.
                obj = copy_object(mpc,obj);
                if nargin>1 && ~isempty(new_baseMVA)
                    obj = obj.tun_baseMVA(new_baseMVA);
                end
            end
        end

        % Number a regional case locally and retain its inverse map.
        [i2e,map_or_case,obj] = external_to_internal(obj)
        obj = internal_to_external(obj)
        obj = assign_bus_area(obj, fname, count)

        % Centralized checks for the reference network.
        obj = run_power_flow(obj,option)
        obj = run_opf_matpower(obj,option)
        obj = run_optimal_power_flow(obj,option)

        % Initial voltages, service status and limits. Despite its name,
        % relax_angle_limit sets the voltage magnitude range.
        obj = flat_start(obj,mode)
        obj = relax_angle_limit(obj,val)
        obj = active_all_generators(obj)
        obj = remove_offline_generators(obj)
        obj = remove_line_limit(obj)
        obj = remove_angle_limit(obj)

        % Network calculations and case export.
        Ybus = create_admittance_matrix(obj)
        save_mpc(obj,fname)

        function mpc = tun_baseMVA(mpc, new_baseMVA)
            % tun_baseMVA - Express branch data on another system MVA base.
            %
            %   mpc = mpc.tun_baseMVA(new_baseMVA)
            %
            %   Voltage bases stay fixed. The physical impedances, charging
            %   admittances, demands, generation and ratings are unchanged.
            %
            % See also MatPowerCasefile.create_admittance_matrix.

            validateattributes(new_baseMVA, {'numeric'}, ...
                {'scalar','real','finite','positive'}, 'tun_baseMVA','new_baseMVA');
            [~, ~, BR_R, BR_X, BR_B] = idx_brch;
            baseMVA_old = mpc.baseMVA;
            % Zbase = Vbase^2 / Sbase. Series impedance in p.u. scales
            % with Sbase, while the shunt susceptance scales inversely.
            % MATPOWER's bus shunts GS and BS are in MW and MVAr at 1 p.u.
            new_baseMVA = double(new_baseMVA);
            ratio   = new_baseMVA/baseMVA_old;
            mpc.baseMVA  = new_baseMVA;
            mpc.branch(:,[BR_R,BR_X]) = mpc.branch(:,[BR_R,BR_X])*ratio;
            mpc.branch(:,BR_B)        = mpc.branch(:,BR_B)/ratio;
        end

        function [Vang, Vmag, P, G] = extract_results(mpc,type)
            % extract_results - Read voltage and injection vectors.
            %
            %   [Vang, Vmag, P, G] = mpc.extract_results('OPF')
            %   [Vang, Vmag, P, G] = mpc.extract_results('PF')
            %
            %   Vang is in radians and Vmag is in per unit. For 'OPF',
            %   P and G are active and reactive generation per generator.
            %   For 'PF', they are net injections per bus after demand.
            %   Both forms use the system MVA base.
            %
            % See also MatPowerCasefile.run_power_flow, extractResult.

            [~, ~, ~, ~, BUS_I, ~, PD, QD, ~, ~, ~, VM, VA] = idx_bus;
            [GEN_BUS, PG, QG, ~, ~, ~, ~, GEN_STATUS] = idx_gen;
            % Voltage entries follow the current bus row order for both
            % models. Convert degrees before forming complex phasors.
            Vang =  mpc.bus(:,VA)/180*pi;
            Vmag =  mpc.bus(:,VM);
            if strcmpi(type,'OPF')
                P          =  mpc.gen(:,PG)/mpc.baseMVA;
                G          =  mpc.gen(:,QG)/mpc.baseMVA;
            elseif strcmpi(type,'PF')
                Pd         =  mpc.bus(:,PD);
                Qd         =  mpc.bus(:,QD);
                % A bus ID can differ from its row number. Sum all online
                % machines at that row, even if several share one bus.
                % Bus shunts already enter the power flow through Ybus.
                on = mpc.gen(:,GEN_STATUS) > 0;
                [known, row] = ismember(mpc.gen(on,GEN_BUS),mpc.bus(:,BUS_I));
                if ~all(known)
                    error('baladin:busIDs', 'An online generator refers to a missing bus.');
                end
                Pg = accumarray(row,mpc.gen(on,PG),[numel(Pd),1]);
                Qg = accumarray(row,mpc.gen(on,QG),[numel(Qd),1]);
                P          =  (Pg - Pd)/mpc.baseMVA;
                G          =  (Qg - Qd)/mpc.baseMVA;
            else
                error('baladin:resultType','Expected ''PF'' or ''OPF''.');
            end
        end

        function plot_figure(mpc_int)
            % plot_figure - Show the connectivity of an internal case.
            %
            %   mpc.plot_figure() uses one node per bus. Parallel lines
            %   share a single edge because Ybus sums their admittances.

            % Off-diagonal entries link different buses. Ignore self
            % admittances and use an undirected edge for each connection.
            Ybus = mpc_int.create_admittance_matrix();
            connected = (Ybus ~= 0);
            G = graph(connected | connected.', 'omitselfloops');
            plot(G,'Layout','force');
        end
    end
end

function count = example_count(name)
% Default region counts of the 43 named examples. The CSVs supply all
% bus labels, including those obtained from areas or graph ordering.
count = [];
switch name
    case {'case9','case14','case5','case15nbr','case18nbr','case_ieee30', ...
          'case33bw','case33mg','case34sa','case51ga','case51he', ...
          'case60nordic','case69','case89pegase','case141','case_ACTIVSg200'}
        count = 2;
    case {'case30','case39','case57'}
        count = 3;
    case 'case24_ieee_rts'
        count = 4;
    case {'case118','case_ACTIVSg500'}
        count = 5;
    case {'case300','case_ACTIVSg2000','case1354pegase'}
        count = 10;
    case {'case1888rte','case2383wp','case2736sp','case2737sop','case2746wop','case2746wp', ...
          'case2869pegase','case3012wp','case3120sp','case3375wp'}
        count = 20;
    case 'case_ACTIVSg25k'
        count = 30;
    case {'case6468rte','case6470rte','case6495rte','case6515rte'}
        count = 40;
    case {'case9241pegase','case_ACTIVSg70k'}
        count = 50;
    case 'case13659pegase'
        count = 80;
end
end

function row = select_count(data,count,name)
% Require a unique row so a malformed CSV cannot change the assignment.
if ~isnumeric(count) || ~isscalar(count) || ~isreal(count) || ...
        ~isfinite(count) || count < 2 || count ~= fix(count)
    error('baladin:region','Supply an integer region count of at least 2.');
end
% Counts can have gaps. Select by the first column.
match = data(:,1) == count;
if nnz(match) ~= 1
    error('baladin:region','Expected one assignment for %s with %d regions. Available counts: %s.', ...
        name,count,num2str(data(:,1)'));
end
row = data(match,:);
end
