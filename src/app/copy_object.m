function output = copy_object(input, output)
    % copy_object - Copy shared MATPOWER fields between structs and objects.
    %
    %   obj = copy_object(mpc,obj) updates matching properties only.
    %   mpc = copy_object(obj) exports nonempty fields as a struct.
    %
    %   When a regional case is updated from a solved MATPOWER case,
    %   preserve splitMPC's local numbering maps and partition metadata.
    field_in  = fieldnames(input);
    if nargin>1
        % Match by name. The two classes need not declare the fields in
        % the same order, and an empty input can clear an old property.
        field_out = fieldnames(output);
        [Lia,idx_out] = ismember(field_in,field_out);
        idx_out   =nonzeros(idx_out);
        Nfield    = sum(Lia);
        idx_in = find(Lia);
        for i = 1:Nfield
            output.(field_out{idx_out(i)}) = input.(field_in{idx_in(i)});
        end
        return
    end
    % A new MATPOWER struct needs no empty optional fields.
    output = struct();
    for i = 1:numel(field_in)
        if ~isempty(input.(field_in{i}))
            output.(field_in{i}) = input.(field_in{i});
        end
    end
end
