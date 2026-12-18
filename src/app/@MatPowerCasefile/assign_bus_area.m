function obj = assign_bus_area(obj, fname, count)
    % assign_bus_area - Assign regional labels to the BUS_AREA column.
    %
    %   obj = obj.assign_bus_area(area)
    %   obj = obj.assign_bus_area('case1354pegase.csv',10)
    %   obj = obj.assign_bus_area('case1888rte.csv',20)
    %   obj = obj.assign_bus_area([bus_id, area])
    %   obj = obj.assign_bus_area('partition.mat')
    %   obj = obj.assign_bus_area()
    %
    %   A numeric vector or a saved CSV partition preserves
    %   bus numbering and row order. Supply one label per current row.
    %   Supply the region count for a CSV with multiple rows.
    %   Benchmark files use the original input rows. Apply them before
    %   filtering or sorting buses if either operation changes the rows.
    %
    %   The other forms group buses by area and renumber them. They use
    %   column 2 of the input matrix, the variable area in the MAT-file,
    %   or the existing BUS_AREA column if no argument is supplied.
    %   Both matrix and file labels must follow the current bus row order.
    %
    % See also MatPowerCasefile.read_partition, idx_bus, ext2int, splitMPC.

    [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, BUS_AREA] = idx_bus;
    if nargin>1
        % Read the same row labels as run_distopf. The legacy MAT-file
        % input below still requests a sort by area.
        if nargin == 3
            fname = MatPowerCasefile.read_partition(fname,size(obj.bus,1),count);
        elseif ischar(fname) || (isstring(fname) && isscalar(fname))
            [~,~,ext] = fileparts(fname);
            if strcmpi(ext,'.csv')
                fname = MatPowerCasefile.read_partition(fname,size(obj.bus,1));
            end
        end
        % The serial solver has already mapped the labels through ext2int.
        % Keep those row indices aligned with the original case when the
        % solution is assembled from the regional generator and bus rows.
        if isnumeric(fname) && isvector(fname) && numel(fname) == size(obj.bus,1)
            obj.bus(:,BUS_AREA) = fname(:);
            return
        end

        % Older partition files store a vector named area. In two-column
        % tables the first column is informational. Read the labels by row.
        if ischar(fname) || isstring(fname)
            f = load(fname, 'area');
            area  = f.area;
        elseif isnumeric(fname) && ismatrix(fname) && size(fname,2) == 2
            area = fname(:,2);
        else
            error('baladin:region', ...
                'Supply a label per bus, a two-column partition, or a CSV or MAT-file.');
        end
        assert(numel(area) == size(obj.bus,1), ...
            'Supply one area label for each bus row.');
        obj.bus(:,BUS_AREA) = area(:);
    end

    % Legacy callers expect a contiguous block of buses in each area.
    % Renumber generator and branch endpoints to follow the sorted buses.
    % obj.i2e(j) retains the bus number that moved to row j.
    % Sort using the outer IDs if this case has already been renumbered.
    % Otherwise a second sort could replace parent IDs with local numbers.
    [~,~,~,~,BUS_I] = idx_bus;
    if ~isempty(obj.i2e) && isequal(obj.bus(:,BUS_I),(1:size(obj.bus,1))')
        obj = obj.internal_to_external();
    end
    [obj.bus, order] = sortrows(obj.bus,BUS_AREA);
    if ~isempty(obj.bus_name)
        obj.bus_name = obj.bus_name(order,:);
    end
    % Rebuild both maps even if sorting happened to restore 1:nb.
    obj.i2e = [];
    [~,obj] = obj.external_to_internal();
end
