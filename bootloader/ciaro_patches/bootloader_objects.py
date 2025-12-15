"""
Bootloader objects for the full bootloader.
These objects define the input format for the bootloader.
"""
from dataclasses import dataclass, field
from typing import List, Optional, Any, Dict
import marshmallow
import marshmallow_dataclass
from marshmallow_oneofschema import OneOfSchema

from starkware.cairo.bootloaders.simple_bootloader.objects import TaskSchema, TaskSpec


@dataclass
class BootloaderConfig:
    """Configuration for the bootloader."""
    simple_bootloader_program_hash: int
    supported_cairo_verifier_program_hashes: List[int]
    applicative_bootloader_program_hash: int

    @property
    def supported_simple_bootloader_hash_list(self) -> List[int]:
        """For compatibility with older format."""
        return [self.simple_bootloader_program_hash]


@dataclass
class PlainPackedOutput:
    """Output for a non-recursive (leaf) task."""
    pass


@dataclass
class CompositePackedOutput:
    """Output for a recursive task that contains child tasks."""
    subtasks: List["PackedOutput"] = field(default_factory=list)


# Union type for PackedOutput (Python 3.9 compatible)
from typing import Union
PackedOutput = Union[PlainPackedOutput, CompositePackedOutput]


class PackedOutputSchema(OneOfSchema):
    """Schema for deserializing PackedOutput."""
    type_schemas = {
        "PlainPackedOutput": marshmallow_dataclass.class_schema(PlainPackedOutput)(),
        "CompositePackedOutput": marshmallow_dataclass.class_schema(CompositePackedOutput)(),
    }

    def get_obj_type(self, obj):
        if isinstance(obj, PlainPackedOutput):
            return "PlainPackedOutput"
        elif isinstance(obj, CompositePackedOutput):
            return "CompositePackedOutput"
        raise Exception(f"Unknown object type: {type(obj)}")

    def get_data_type(self, data):
        # Default to PlainPackedOutput if empty dict
        if not data or data == {}:
            return "PlainPackedOutput"
        if "subtasks" in data:
            return "CompositePackedOutput"
        return "PlainPackedOutput"


@dataclass
class BootloaderInput:
    """Input for the full bootloader."""
    bootloader_config: BootloaderConfig
    packed_outputs: List[Any]  # List of PackedOutput
    tasks: List[Any]  # List of task specifications
    fact_topologies_path: Optional[str] = None
    single_page: bool = False

    class Schema(marshmallow.Schema):
        """Marshmallow schema for BootloaderInput."""

        class Meta:
            unknown = marshmallow.EXCLUDE

        bootloader_config = marshmallow.fields.Nested(
            marshmallow_dataclass.class_schema(BootloaderConfig)()
        )
        packed_outputs = marshmallow.fields.List(
            marshmallow.fields.Dict()
        )
        tasks = marshmallow.fields.List(marshmallow.fields.Nested(TaskSchema))
        fact_topologies_path = marshmallow.fields.String(allow_none=True)
        single_page = marshmallow.fields.Boolean(load_default=False)

        @marshmallow.post_load
        def make_bootloader_input(self, data, **kwargs):
            # Convert packed_outputs dicts to PlainPackedOutput objects
            packed_outputs = []
            for po in data.get("packed_outputs", []):
                if not po or po == {}:
                    packed_outputs.append(PlainPackedOutput())
                elif "subtasks" in po:
                    packed_outputs.append(CompositePackedOutput(subtasks=po["subtasks"]))
                else:
                    packed_outputs.append(PlainPackedOutput())

            return BootloaderInput(
                bootloader_config=data["bootloader_config"],
                packed_outputs=packed_outputs,
                tasks=data["tasks"],
                fact_topologies_path=data.get("fact_topologies_path"),
                single_page=data.get("single_page", False),
            )

    def dump(self) -> Dict[str, Any]:
        """Serialize BootloaderInput to dict."""
        packed_outputs_data = []
        for po in self.packed_outputs:
            if isinstance(po, PlainPackedOutput):
                packed_outputs_data.append({})
            elif isinstance(po, CompositePackedOutput):
                packed_outputs_data.append({"subtasks": po.subtasks})

        tasks_data = []
        for task in self.tasks:
            if hasattr(task, 'dump'):
                tasks_data.append(task.dump())
            else:
                tasks_data.append(task)

        return {
            "bootloader_config": {
                "simple_bootloader_program_hash": self.bootloader_config.simple_bootloader_program_hash,
                "supported_cairo_verifier_program_hashes": self.bootloader_config.supported_cairo_verifier_program_hashes,
                "applicative_bootloader_program_hash": self.bootloader_config.applicative_bootloader_program_hash,
            },
            "packed_outputs": packed_outputs_data,
            "tasks": tasks_data,
            "fact_topologies_path": self.fact_topologies_path,
            "single_page": self.single_page,
        }
