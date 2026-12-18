function obj = internal_to_external(obj)
    % internal_to_external - Restore bus numbers in a renumbered case.
    %
    %   obj = obj.internal_to_external()
    %
    %   Uses the map saved by external_to_internal or by the area-sorting
    %   form of assign_bus_area. It preserves the current row order.
    %   To restore rows excluded when loading a full network, use
    %   MATPOWER's int2ext on the original case struct with its order field.
    %
    % See also MatPowerCasefile.external_to_internal, int2ext.

    [~,~,~,~,BUS_I] = idx_bus;
    nb = size(obj.bus,1);
    if numel(obj.i2e) ~= nb || ~isequal(obj.bus(:,BUS_I),(1:nb)')
        error('baladin:numbering', ...
            'Expected consecutive bus numbers and a saved map from external_to_internal.');
    end
    % Update generator buses and both branch endpoints along with BUS_I.
    % A regional map may refer to a nonconsecutive subset of the parent.
    [obj.bus,obj.gen,obj.branch] = int2ext(obj.i2e,obj.bus,obj.gen,obj.branch);
end
